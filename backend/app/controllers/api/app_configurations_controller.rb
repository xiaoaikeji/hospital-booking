module Api
  class AppConfigurationsController < ActionController::API
    include BookingDirectory

    before_action :load_app
    rate_limit to: 600, within: 1.minute, only: :show,
      by: -> { "#{@app.id}:#{IpLocation.client_address(request)}" },
      with: -> {
        response.set_header("Retry-After", "60")
        render json: { code: "rate_limited", message: "请求过于频繁，请稍后刷新排班" }, status: :too_many_requests
      }

    def show
      config = @app.slice(:provider, :appid, :nickname, :status)
      return render json: config, status: :forbidden unless @app.accessible?

      config.merge!(MiniProgramPresentation.for(@app).public_values) if @app.code_capable?
      config[:links] = link_groups.transform_values do |group|
        group.effective.map do |link|
          link.slice(:id, :name, :link_type, :url, :params).merge(
            image_url: (api_app_configuration_image_url(@app.provider, @app.appid, link.id, link.image.blob.key) if link.image.attached?)
          )
        end
      end
      config[:directory] = directory
      now = Time.current
      today = now.to_date
      dates = today..(today + ScheduleCalendar::DAYS - 1)
      config[:server_time] = (now.to_r * 1000).to_i
      config[:schedule_refresh_at] = (today + 1).in_time_zone.to_i * 1000
      appointment = AppointmentSettings.new
      config[:schedule] = ScheduleCalendar.new(booking_doctors.map(&:id), dates, settings: appointment)
        .cached_availability(time_slots: params[:schedule_format] == "time_slots")
      config[:appointment] = appointment.public_values
      profile = HospitalProfile.new
      config[:hospital] = profile.public_values
      image = profile.record&.hospital_image
      if image&.attached?
        config[:hospital][:image_url] = api_app_hospital_image_url(@app.provider, @app.appid, image.blob.key)
      end
      render json: config
    end

    def image
      return head :forbidden unless @app.accessible?

      link = link_groups.values.flat_map(&:effective).find { |entry| entry.id.to_s == params[:id] }
      render_image(link&.image)
    end

    def hospital_image
      return head :forbidden unless @app.accessible?

      render_image(HospitalProfile.load_record&.hospital_image)
    end

    def directory_image
      return head :forbidden unless @app.accessible?

      entry = if params[:collection] == "departments"
        department = Department.find_by(id: params[:id])
        department if department&.visible_in_booking?
      else
        booking_doctor_scope.find_by(id: params[:id])
      end
      render_image(entry&.image)
    end

    private

    def directory
      {
        departments: booking_departments.map do |department, depth|
          image_url = directory_image_url("departments", department)
          { id: department.id.to_s, name: department.name, depth: depth, parent_id: department.parent_id&.to_s,
            icon: (department.name.each_grapheme_cluster.first unless image_url), image_url: image_url }
        end,
        doctors: serialize_booking_doctors(booking_doctors)
      }
    end

    def booking_doctors = @booking_doctors ||= booking_doctor_scope.ordered.to_a

    def render_image(image)
      raise ActiveRecord::RecordNotFound unless image&.attached? && image.blob.key == params[:key]

      StorageConfiguration.refresh!
      send_data image.download, type: image.content_type, disposition: "inline", filename: image.blob.key
    rescue ActiveStorage::FileNotFoundError
      head :not_found
    rescue IntegrationSettings::ConfigurationError
      head :service_unavailable
    end

    def load_app
      response.headers["Cache-Control"] = "no-store"
      @app = App.where(app_type: "mini_program").find_by!(provider: params[:provider], appid: params[:appid])
    end

    def link_groups = PageLinkConfiguration.new(app: @app).groups
  end
end
