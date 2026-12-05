// MapLibre is about a megabyte, so it is fetched only when a map hook mounts, once per page load.
// A failed fetch is forgotten so the next map hook retries instead of reusing the rejection.
let loading = null

const MAP_LOAD_FAILED_MESSAGE = "Nie udało się wczytać mapy. Odśwież stronę."
const MAP_LOAD_FAILED_CLASSES = ["flex", "items-center", "justify-center", "p-4", "text-sm", "text-muted"]

export const loadMapLibre = () => {
  loading ||= import("../../vendor/maplibre-gl")
    .then(module => module.default)
    .catch(error => {
      loading = null
      throw error
    })
  return loading
}

export const showMapLoadFailure = (element, error) => {
  console.error("MapLibre failed to load", error)
  element.textContent = MAP_LOAD_FAILED_MESSAGE
  element.classList.add(...MAP_LOAD_FAILED_CLASSES)
}

const POLISH_PLACE_NAME = ["coalesce", ["get", "name:pl"], ["get", "name"], ["get", "name:latin"]]

const NAME_PROPERTY = /^name(?:[:_].*)?$/
const NAME_TOKEN = /\{name(?:[:_][^}]*)?\}/

const showsPlaceName = textField => {
  if (typeof textField === "string") return NAME_TOKEN.test(textField)
  if (Array.isArray(textField)) {
    const [operator, property] = textField
    if (operator === "get" && typeof property === "string" && NAME_PROPERTY.test(property)) return true
    return textField.some(showsPlaceName)
  }
  if (textField !== null && typeof textField === "object") return Object.values(textField).some(showsPlaceName)
  return false
}

// The base style labels places in English or Latin script; call on "load", before adding the app's own layers.
// Only name labels change: road shields, refs and house numbers keep their own text.
export const preferPolishPlaceNames = map => {
  const layers = map.getStyle()?.layers ?? []
  layers
    .filter(layer => layer.type === "symbol" && showsPlaceName(map.getLayoutProperty(layer.id, "text-field")))
    .forEach(layer => map.setLayoutProperty(layer.id, "text-field", POLISH_PLACE_NAME))
}
