import {loadMapLibre, preferPolishPlaceNames, showMapLoadFailure} from "./maplibre"

// Mirrors --color-ink in assets/css/tokens.css (MapLibre needs a literal colour).
const MARKER_COLOR = "#1F3A3D"
const POLAND_CENTER = [19.3, 52.0]
const POLAND_ZOOM = 5.4
const POINT_ZOOM = 12

const pointFromDataset = ({lat, lng}) => {
  const latitude = parseFloat(lat)
  const longitude = parseFloat(lng)
  return Number.isFinite(latitude) && Number.isFinite(longitude) ? [longitude, latitude] : null
}

export const LocationPicker = {
  mounted() {
    this.point = pointFromDataset(this.el.dataset)
    this.marker = null
    this.map = null
    this.removed = false

    this.handleEvent("location_set", ({lat, lng}) => {
      this.point = lat == null || lng == null ? null : [lng, lat]
      if (this.map) this.showPoint()
    })

    loadMapLibre().then(
      maplibregl => {
        if (!this.removed) this.createMap(maplibregl)
      },
      error => {
        if (!this.removed) showMapLoadFailure(this.el, error)
      },
    )
  },

  destroyed() {
    this.removed = true
    if (this.map) this.map.remove()
  },

  createMap(maplibregl) {
    const point = this.point

    this.maplibregl = maplibregl
    this.map = new maplibregl.Map({
      container: this.el,
      style: this.el.dataset.styleUrl,
      center: point || POLAND_CENTER,
      zoom: point ? POINT_ZOOM : POLAND_ZOOM,
      attributionControl: {compact: true},
    })
    this.map.addControl(new maplibregl.NavigationControl({showCompass: false}), "top-right")
    this.map.getCanvas().style.cursor = "crosshair"
    this.map.on("load", () => preferPolishPlaceNames(this.map))
    this.showPoint()

    this.map.on("click", ({lngLat}) => {
      this.point = [lngLat.lng, lngLat.lat]
      this.placeMarker(this.point)
      this.pushEvent("location_picked", {lat: lngLat.lat, lng: lngLat.lng})
    })
  },

  showPoint() {
    if (this.point) {
      this.placeMarker(this.point)
    } else {
      this.removeMarker()
    }
  },

  placeMarker(lngLat) {
    if (!this.marker) this.marker = new this.maplibregl.Marker({color: MARKER_COLOR}).setLngLat(lngLat).addTo(this.map)
    this.marker.setLngLat(lngLat)
  },

  removeMarker() {
    if (this.marker) this.marker.remove()
    this.marker = null
  },
}
