// 分类 → 油画风格食物缩略图（static 维护，避免页内重复逻辑）
export function catPhoto(category: string): Resource {
  switch (category) {
    case '主食': return $r('app.media.photo_staple')
    case '荤菜': return $r('app.media.photo_meat')
    case '素菜': return $r('app.media.photo_veg')
    case '蛋奶': return $r('app.media.photo_egg_dairy')
    case '饮品': return $r('app.media.photo_drink')
    case '水果': return $r('app.media.photo_fruit')
    case '零食': return $r('app.media.photo_snack')
    case '汤锅': return $r('app.media.photo_soup')
    default: return $r('app.media.photo_plate')
  }
}
