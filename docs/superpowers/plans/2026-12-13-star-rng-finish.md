# Star RNG next test build

**Goal:** Deliver a cohesive candidate based on the verified mobile branch, without touching live data, balance or release.

**Architecture:** Keep the existing server endpoints, locale, assets and UI state. Build original Toybox-inspired rewards on top of shared client policy. Make reveal motion bounded and resize large crate results as a scrollable grid. Allow DataStore writes only after a successful load; preserve schemas and valid saves.

- [x] Verify claim state and reference styling in the reward list.
- [x] Bound reveal and crate layout across viewport sizes and reduced motion.
- [x] Guard Studio fallback sessions against writes, regression-test against the real service with stubs.
- [x] Verify all code and embedded scripts; create an isolated candidate.
