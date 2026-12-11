// 修改后重新编译，A 使用第一套，B 使用第二套。
export const APPEARANCE = 'B'
export const secondAppearance = APPEARANCE === 'B'

// 微信原生 tab 页仍在 pages.json 注册。这里控制 B 底栏显示哪些入口及其顺序。
export const secondTabBar = [
  { label: '首页', url: '/pages/index/index', link_type: 'tab', icon: 'home' },
  { label: '预约挂号', url: '/pages/booking/index', link_type: 'tab', icon: 'booking' },
  { label: '我的', url: '/pages/ucenter/index', link_type: 'tab', icon: 'profile' },
]
