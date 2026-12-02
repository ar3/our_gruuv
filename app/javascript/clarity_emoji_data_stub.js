// BlockNote's emoji-data entry eagerly pulls ~3MB of locale packs into the
// main bundle. Clarity Library does not need emoji localization on first paint;
// keep a tiny stub so slash-menu emoji stays available later without the cost.
export async function loadFrimousseData(_locale = "en") {
  return {
    locale: "en",
    categories: [],
    skinTones: {
      light: "Light",
      "medium-light": "Medium-Light",
      medium: "Medium",
      "medium-dark": "Medium-Dark",
      dark: "Dark"
    },
    emojis: []
  }
}

export function searchEmojis(emojis, _query, _locale = "en") {
  return Array.isArray(emojis) ? emojis : []
}
