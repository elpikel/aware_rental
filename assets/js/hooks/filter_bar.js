// The Search list header. At the top of the list it shows everything; once the list has scrolled
// far enough for the header to be pinned, it shows as one slim bar whose filter card the visitor can
// open in place. The list scrolls in #list-scroll from lg up and with the page below lg, so both count;
// without #list-scroll only the page scrolls. Escape closes the card opened from the slim bar.
// reveal_row centres a row the server jumped the list to, so the pinned slim bar never covers it;
// focus_element hands focus to the first row when the focused Pokaż wcześniejsze button disappears.
// LiveView patches drop what is set here, so apply() runs after every patch; app.css does the layout.
const TOGGLE_SELECTOR = "#toggle-filters"
const MIN_SCROLLED_DEPTH = 8
const CLOSE_OPENED_PANEL_AFTER = 48
const WIDE_LAYOUT = window.matchMedia("(min-width: 64rem)")

export const FilterBar = {
  mounted() {
    this.scroller = document.getElementById(this.el.dataset.scrollerId)
    // Below lg the list box is display: contents (no box to measure), so the layout's top stands in.
    this.listTop =
      document.getElementById(this.el.dataset.listTopId) || this.scroller || this.el.parentElement || this.el
    this.scrolled = false
    // Below lg the map comes right after the filters, so they start folded and the map shows at once.
    this.openAtTop = WIDE_LAYOUT.matches
    this.openedWhileScrolledAt = null
    this.fullHeight = this.el.offsetHeight
    this.frame = null

    this.onScroll = () => {
      this.frame ||= requestAnimationFrame(() => {
        this.frame = null
        this.followScroll()
      })
    }
    this.onClick = event => {
      if (event.target.closest(TOGGLE_SELECTOR)) this.toggle()
    }
    this.onKeydown = event => {
      if (event.key === "Escape" && this.openedWhileScrolled()) this.closeOpenedWhileScrolled()
    }
    this.resizeObserver = new ResizeObserver(() => this.measure())

    this.el.addEventListener("click", this.onClick)
    this.el.addEventListener("keydown", this.onKeydown)
    this.scroller?.addEventListener("scroll", this.onScroll, {passive: true})
    window.addEventListener("scroll", this.onScroll, {passive: true})
    window.addEventListener("resize", this.onScroll, {passive: true})
    this.resizeObserver.observe(this.el)
    this.handleEvent("filters_changed", () => {
      if (this.openedWhileScrolled()) this.openAtTop = WIDE_LAYOUT.matches
      this.scrollListToTop()
    })
    this.handleEvent("list_reset", () => {
      if (this.scroller) this.scroller.scrollTop = 0
    })
    // Below lg the map sits above the list in the page's own scroll: jumping to the row would carry the
    // map, and the card on it, off screen, so the row is marked but the page stays put.
    this.handleEvent("reveal_row", ({id}) => {
      if (!WIDE_LAYOUT.matches) return
      document.getElementById(id)?.scrollIntoView({block: "center", behavior: "instant"})
    })
    this.handleEvent("focus_element", ({id}) => document.getElementById(id)?.focus())

    this.apply()
    this.followScroll()
  },

  updated() {
    this.apply()
  },

  destroyed() {
    this.el.removeEventListener("click", this.onClick)
    this.el.removeEventListener("keydown", this.onKeydown)
    this.scroller?.removeEventListener("scroll", this.onScroll)
    window.removeEventListener("scroll", this.onScroll)
    window.removeEventListener("resize", this.onScroll)
    this.resizeObserver.disconnect()
    if (this.frame) cancelAnimationFrame(this.frame)
  },

  apply() {
    const panelOpen = this.scrolled ? this.openedWhileScrolled() : this.openAtTop

    this.el.toggleAttribute("data-enhanced", true)
    this.el.toggleAttribute("data-scrolled", this.scrolled)
    this.el.toggleAttribute("data-panel-open", panelOpen)
    this.el.style.setProperty("--filter-bar-full-height", `${this.fullHeight}px`)
    this.el.querySelector(TOGGLE_SELECTOR)?.setAttribute("aria-expanded", String(panelOpen))
  },

  toggle() {
    if (this.scrolled) {
      this.openedWhileScrolledAt = this.openedWhileScrolledAt === null ? this.depth() : null
    } else {
      this.openAtTop = !this.openAtTop
    }
    this.apply()
  },

  openedWhileScrolled() {
    return this.scrolled && this.openedWhileScrolledAt !== null
  },

  closeOpenedWhileScrolled() {
    this.openedWhileScrolledAt = null
    this.apply()
    this.el.querySelector(TOGGLE_SELECTOR)?.focus()
  },

  followScroll() {
    const depth = this.depth()
    const scrolled = depth > this.pinnedDepth()
    const scrolledPastOpenedPanel =
      this.openedWhileScrolledAt !== null && Math.abs(depth - this.openedWhileScrolledAt) > CLOSE_OPENED_PANEL_AFTER

    if (scrolled === this.scrolled && !scrolledPastOpenedPanel) return
    this.scrolled = scrolled
    this.openedWhileScrolledAt = null
    this.apply()
  },

  // How far the list has scrolled: inside #list-scroll plus how far the page has moved its top above the viewport.
  depth() {
    const pageDepth = Math.max(0, -this.listTop.getBoundingClientRect().top)
    return (this.scroller?.scrollTop ?? 0) + pageDepth
  },

  // The header sticks with a negative top, so it is pinned once everything above its slim bar has scrolled away.
  pinnedDepth() {
    const stickyTop = parseFloat(getComputedStyle(this.el).top) || 0
    return Math.max(MIN_SCROLLED_DEPTH, -stickyTop)
  },

  measure() {
    if (this.scrolled || this.el.offsetHeight === this.fullHeight) return
    this.fullHeight = this.el.offsetHeight
    this.apply()
  },

  scrollListToTop() {
    if (this.scroller) this.scroller.scrollTop = 0
    const listTop = this.listTop.getBoundingClientRect().top
    if (listTop < 0) window.scrollBy({top: listTop})
  },
}
