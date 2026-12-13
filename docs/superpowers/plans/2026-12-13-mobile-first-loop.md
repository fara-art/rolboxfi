# Star RNG mobile first loop implementation plan

**Goal:** Keep the existing Star RNG game and improve its first-play flow and phone controls without editing the live experience.

**Architecture:** Keep existing player state, remotes, and UI screens. Put tested sizing and tutorial transitions in a pure shared module. Add an opt-in LihFolk-style main action and keep secondary actions unchanged.

- [x] Test phone target sizing, modal visibility, and onboarding transitions with Luau.
- [x] Integrate tested policy into the HUD, windows and tutorial; keep EN/RU and existing save fields.
- [x] Compile Luau, run source checks, rebuild and verify the Studio file.
- [x] Deliver the isolated version; document what still needs Studio/device testing.
