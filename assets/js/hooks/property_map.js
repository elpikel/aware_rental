import {loadMapLibre, preferPolishPlaceNames, showMapLoadFailure} from "./maplibre"

// Colours mirror the tokens in assets/css/tokens.css (MapLibre paint properties need literal values).
const COLORS = {
  ink: "#1F3A3D",
  brand: "#2FCF9F",
  construction: "#9DB0AE",
  planned: "#FFFFFF",
  plannedBorder: "#55696B",
  white: "#FFFFFF",
}

const SOURCE_ID = "properties"
const SELECTED_SOURCE_ID = "property-selected"
const CLUSTERS_LAYER_ID = "property-clusters"
const CLUSTER_COUNT_LAYER_ID = "property-cluster-count"
const POINTS_LAYER_ID = "property-points"
const SELECTED_POINT_LAYER_ID = "property-selected"
const SELECTED_LABEL_LAYER_ID = "property-selected-label"
const POLAND_CENTER = [19.3, 52.0]
const POLAND_ZOOM = 5.4
const FIT_OPTIONS = {padding: 64, maxZoom: 10}
const MOVE_REPORT_DELAY_MS = 250
// Passed as event data on every move the hook starts itself, so its moveend is not reported as the visitor's.
const OWN_MOVE = {ownMove: true}

const EMPTY_COLLECTION = {type: "FeatureCollection", features: []}

const toFeature = ({id, name, status, lat, lng}) => ({
  type: "Feature",
  id,
  geometry: {type: "Point", coordinates: [lng, lat]},
  properties: {id, name, status},
})

const toFeatureCollection = points => ({type: "FeatureCollection", features: points.map(toFeature)})

const selectedCollection = point => (point ? toFeatureCollection([point]) : EMPTY_COLLECTION)

const sourceKey = ({url, points}) => url ?? JSON.stringify(points ?? [])

const clustersLayer = () => ({
  id: CLUSTERS_LAYER_ID,
  type: "circle",
  source: SOURCE_ID,
  filter: ["has", "point_count"],
  paint: {
    "circle-color": COLORS.ink,
    "circle-stroke-color": COLORS.white,
    "circle-stroke-width": 2,
    "circle-radius": ["step", ["get", "point_count"], 16, 25, 20, 100, 26],
  },
})

const clusterCountLayer = () => ({
  id: CLUSTER_COUNT_LAYER_ID,
  type: "symbol",
  source: SOURCE_ID,
  filter: ["has", "point_count"],
  layout: {
    "text-field": ["get", "point_count_abbreviated"],
    "text-font": ["Noto Sans Bold"],
    "text-size": 12,
    "text-allow-overlap": true,
    "text-ignore-placement": true,
  },
  paint: {"text-color": COLORS.white},
})

const pointsLayer = () => ({
  id: POINTS_LAYER_ID,
  type: "circle",
  source: SOURCE_ID,
  filter: ["!", ["has", "point_count"]],
  paint: {
    "circle-color": [
      "match", ["get", "status"],
      "available", COLORS.brand,
      "under_construction", COLORS.construction,
      "planned", COLORS.planned,
      COLORS.brand,
    ],
    "circle-stroke-color": ["match", ["get", "status"], "planned", COLORS.plannedBorder, COLORS.white],
    "circle-stroke-width": 2,
    "circle-radius": ["case", ["boolean", ["feature-state", "hover"], false], 9, 6],
  },
})

const selectedPointLayer = () => ({
  id: SELECTED_POINT_LAYER_ID,
  type: "circle",
  source: SELECTED_SOURCE_ID,
  paint: {
    "circle-color": COLORS.ink,
    "circle-radius": 10,
    "circle-stroke-color": COLORS.white,
    "circle-stroke-width": 3,
  },
})

const selectedLabelLayer = () => ({
  id: SELECTED_LABEL_LAYER_ID,
  type: "symbol",
  source: SELECTED_SOURCE_ID,
  layout: {
    "text-field": ["get", "name"],
    "text-font": ["Noto Sans Bold"],
    "text-size": 13,
    "text-offset": [0, 1.2],
    "text-anchor": "top",
    "text-allow-overlap": true,
    "text-ignore-placement": true,
  },
  paint: {
    "text-color": COLORS.ink,
    "text-halo-color": COLORS.white,
    "text-halo-width": 2,
  },
})

export const PropertyMap = {
  mounted() {
    this.points = null
    this.selected = null
    this.selectable = this.el.hasAttribute("data-selectable")
    this.reportsMoves = this.el.hasAttribute("data-reports-moves")
    this.loaded = false
    this.hoveredId = null
    this.removed = false
    this.shownKey = null
    this.visitorMoved = false
    this.moveReportTimer = null
    this.loadErrorLogged = false

    this.handleEvent("points_changed", points => this.showPoints(points))
    this.handleEvent("property_selected", point => this.select(point))

    loadMapLibre().then(
      maplibregl => {
        if (!this.removed) this.createMap(maplibregl)
      },
      error => {
        if (!this.removed) showMapLoadFailure(this.el, error)
      },
    )
  },

  reconnected() {
    if (this.loaded && this.visitorMoved) this.reportView()
  },

  destroyed() {
    this.removed = true
    clearTimeout(this.moveReportTimer)
    if (this.map) this.map.remove()
  },

  createMap(maplibregl) {
    this.maplibregl = maplibregl
    this.map = new maplibregl.Map({
      container: this.el,
      style: this.el.dataset.styleUrl,
      center: POLAND_CENTER,
      zoom: POLAND_ZOOM,
      attributionControl: {compact: true},
    })
    this.map.addControl(new maplibregl.NavigationControl({showCompass: false}), "top-right")
    this.popup = new maplibregl.Popup({closeButton: false, closeOnClick: false, offset: 12})

    this.map.on("load", () => this.onLoad())
  },

  onLoad() {
    preferPolishPlaceNames(this.map)
    this.map.addSource(SOURCE_ID, {
      type: "geojson",
      data: EMPTY_COLLECTION,
      promoteId: "id",
      cluster: true,
      clusterRadius: 50,
      clusterMaxZoom: 11,
    })
    this.map.addSource(SELECTED_SOURCE_ID, {type: "geojson", data: EMPTY_COLLECTION})
    this.map.addLayer(clustersLayer())
    this.map.addLayer(clusterCountLayer())
    this.map.addLayer(pointsLayer())
    this.map.addLayer(selectedPointLayer())
    this.map.addLayer(selectedLabelLayer())

    this.map.on("error", event => this.onSourceError(event))
    this.map.on("mousemove", POINTS_LAYER_ID, event => this.hover(event.features[0]))
    this.map.on("mouseleave", POINTS_LAYER_ID, () => this.unhover())
    this.map.on("mouseenter", CLUSTERS_LAYER_ID, () => this.setPointer(true))
    this.map.on("mouseleave", CLUSTERS_LAYER_ID, () => this.setPointer(false))
    this.map.on("click", CLUSTERS_LAYER_ID, event => this.expandCluster(event.features[0]))
    if (this.selectable) {
      this.map.on("click", POINTS_LAYER_ID, event => {
        this.pushEvent("select_property", {id: event.features[0].properties.id, from: "map"})
      })
    }
    if (this.reportsMoves) {
      this.map.on("movestart", event => {
        if (event.ownMove) clearTimeout(this.moveReportTimer)
      })
      this.map.on("moveend", event => {
        if (!event.ownMove) this.scheduleViewReport()
      })
    }

    this.loaded = true
    if (this.points) this.applyPoints({duration: 0})
  },

  showPoints(points) {
    this.points = points
    this.selected = points.selected
    if (this.loaded) this.applyPoints({duration: 400})
  },

  applyPoints({duration}) {
    const key = sourceKey(this.points)
    if (key !== this.shownKey) {
      this.shownKey = key
      this.unhover()
      const {url, points} = this.points
      const data = url ? new URL(url, window.location.href).href : toFeatureCollection(points)
      this.map.getSource(SOURCE_ID).setData(data)
      this.fitTo(this.points.bbox, duration)
    }
    this.drawSelected()
  },

  fitTo(bbox, duration) {
    this.visitorMoved = false
    clearTimeout(this.moveReportTimer)
    if (!bbox) return
    const [west, south, east, north] = bbox
    this.map.fitBounds([[west, south], [east, north]], {...FIT_OPTIONS, duration}, OWN_MOVE)
  },

  select(point) {
    this.selected = point
    if (!this.loaded) return

    this.drawSelected()
    this.revealSelected()
  },

  drawSelected() {
    this.map.getSource(SELECTED_SOURCE_ID).setData(selectedCollection(this.selected))
  },

  revealSelected() {
    if (!this.selected) return

    const coordinates = [this.selected.lng, this.selected.lat]
    if (!this.map.getBounds().contains(coordinates)) this.map.easeTo({center: coordinates}, OWN_MOVE)
  },

  async expandCluster(feature) {
    const source = this.map.getSource(SOURCE_ID)
    try {
      const zoom = await source.getClusterExpansionZoom(feature.properties.cluster_id)
      this.map.easeTo({center: feature.geometry.coordinates, zoom})
    } catch (error) {
      console.error("Cluster could not be expanded", error)
    }
  },

  scheduleViewReport() {
    clearTimeout(this.moveReportTimer)
    this.moveReportTimer = setTimeout(() => {
      this.visitorMoved = true
      this.reportView()
    }, MOVE_REPORT_DELAY_MS)
  },

  reportView() {
    const bounds = this.map.getBounds()
    this.pushEvent("map_moved", {
      west: bounds.getWest(),
      south: bounds.getSouth(),
      east: bounds.getEast(),
      north: bounds.getNorth(),
    })
  },

  onSourceError(event) {
    if (event.sourceId !== SOURCE_ID || this.loadErrorLogged) return
    this.loadErrorLogged = true
    console.error("Map points could not be loaded", event.error)
  },

  hover(feature) {
    if (this.hoveredId !== null && this.hoveredId !== feature.id) this.setHover(this.hoveredId, false)
    this.hoveredId = feature.id
    this.setHover(feature.id, true)
    if (this.selectable) this.setPointer(true)
    this.popup.setLngLat(feature.geometry.coordinates).setText(feature.properties.name).addTo(this.map)
  },

  unhover() {
    if (this.hoveredId !== null) this.setHover(this.hoveredId, false)
    this.hoveredId = null
    this.setPointer(false)
    this.popup.remove()
  },

  setPointer(pointer) {
    this.map.getCanvas().style.cursor = pointer ? "pointer" : ""
  },

  setHover(id, hover) {
    this.map.setFeatureState({source: SOURCE_ID, id}, {hover})
  },
}
