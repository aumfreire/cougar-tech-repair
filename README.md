# Cougar Tech Repair: Work Order App

IS 543 final exam. A SwiftUI + SwiftData iOS app that replaces a repair desk's paper work orders and four-lane pin board.

- **Plan, data model, edge cases and deviations:** [PLAN.md](PLAN.md)
- **App source:** [CougarTech/](CougarTech/) (MVVM: `Model/`, `ViewModel/`, `View/`, `Utility/`)

## Features
- Intake form with validation (phone auto-format, brand picker with logos, warranty, platform)
- Four-lane board (Not Started / In Progress / Contact Owner / Complete) with swipe-to-move
- Technician log with tech and timestamp. Authors can edit for 5 minutes, then it locks
- Follow-up timer (green < 24h, amber 24–48h, red > 48h) and a "Record contact" reset with confirmation
- PIN clock-in (Alex 1111 · Sam 2222 · Morgan 3333), shift-handoff card, My Jobs tab
- Skills-based Apple escalation with an Apple Queue, and a follow-up queue sorted by most overdue
- Archive with restore and a 90-day purge

## Run
Open `CougarTech/CougarTech.xcodeproj` in Xcode and run on an iOS 18+ simulator. Demo data seeds on first launch; **⋯ → Reset demo data** reseeds it.

Brand logos from [Simple Icons](https://simpleicons.org) (CC0).
