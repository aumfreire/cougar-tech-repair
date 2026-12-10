# PLAN — Cougar Tech Repair: Work Order App

## Problem

Cougar Tech's repair desk tracks every repair on a handwritten form pinned to a four-lane board. Contact info is hard to read, forms get lost, and work is repeated or dropped at shift change because technicians have to read each other's handwriting. Computers sit for days without anyone calling the customer, and Apple repairs pile up unseen in front of the one Apple-certified technician. This app replaces the paper with a digital work order system on a phone:
- Structured intake.
- A four-lane board everyone can see.
- A permanent, timestamped log for each technician that survives shift changes.
- A follow-up timer and queue that make the shop's 48-hour contact rule hard to break.
- Assignment based on skills, so Apple jobs reach the qualified technician.

## Stack & persistence

- **Native iOS: SwiftUI + SwiftData**, built in the MVVM style of the professor's examples:
  - `@Observable` ViewModel with `ContextReferencing` and the `@SwiftDataViewModel` wrapper.
  - The ViewModel is split into "Model access" and "User intents" sections.
- **Persistence:** a SwiftData `ModelContainer` stored on disk, so data survives relaunching the app. SwiftData is the brief's minimum for Apple apps.
- **Why it fits 45 minutes:** the project comes from my own pre-exam template (`tools/new_app.sh`), which already builds and runs. There's no backend and no setup time. The acting technician is stored with `@AppStorage`.
- **Runs in:** the iOS Simulator (iPhone 18 Pro).

## Data model

```
Technician (static struct, fixed list — not stored)
  name: String            Alex | Sam | Morgan
  title: String           "Tech A" | "Tech B" | "Apple-certified"
  skills: Set<Skill>      Alex {pc} · Sam {pc} · Morgan {apple, pc}
  pin: String             4-digit clock-in PIN (Alex 1111 · Sam 2222 · Morgan 3333)

enum Lane:  ready | inProgress | contactOwner | complete
enum Skill: apple | pc
enum Platform: apple | windows | android | other
Brand (static list): Apple, Dell, HP, Lenovo, Microsoft, ASUS, Acer, Samsung (+ "Other" typed)

WorkOrder (@Model)
  id: UUID
  customerName: String          required
  phone: String                 at least one of phone / email required
  email: String
  deviceMake: String            required
  deviceModel: String           required
  problem: String               required
  isUnderWarranty: Bool
  laneRaw: String               → Lane
  requiredSkillRaw: String      → Skill (prefilled from make: Apple/Mac → apple, else pc)
  assignedTechName: String?     must have requiredSkill
  createdAt: Date
  lastContactedAt: Date         set to createdAt at intake
  isArchived: Bool
  archivedAt: Date?
  platformRaw: String           → Platform (apple | windows | android | other), prefilled from brand
  logEntries: [LogEntry]        @Relationship(deleteRule: .cascade)

LogEntry (@Model)
  id: UUID
  technicianName: String
  timestamp: Date
  note: String                  required, non-empty
  isSystem: Bool                true for automatic entries (moved, contacted, escalated)
  workOrder: WorkOrder?         inverse
```

**Relationships:**
- WorkOrder 1 — * LogEntry. Purging a work order deletes its log entries with it.
- A WorkOrder points to an assigned Technician by name.
- The Technician's skills decide who can be assigned.

**Computed values:**
- `hoursSinceContact = now − lastContactedAt`.
- `followUpStatus` (in priority order):
  1. `.done` if the lane is Complete.
  2. `.red` if over 48h.
  3. `.amber` if 24–48h.
  4. `.green` otherwise.

## Screens & user flows

**Clock-in screen** (shown until a tech clocks in): tap your name and enter your 4-digit PIN. Every action is stamped with the clocked-in tech. Tapping your name in any toolbar shows **Clock out**.

**Bottom tabs:** Board / Follow-up / My Jobs / Apple Queue. Switching tabs always returns to that tab's list.

1. **Board**
   - Segmented picker for the four lanes, with a count on each.
   - Below it, a list of cards. Each card shows customer, device, a colored follow-up dot with "Xh since contact", the assigned tech, a warranty badge, and an Apple badge.
   - Toolbar: an **signed-in tech button** (Clock out), a **+** button for new orders, and a menu with Archived and Reset demo data.
   - Swipes on a card:
     - **Swipe right:** move to the previous or next lane.
     - **Swipe left:** Archive.
2. **Follow-up**
   - Open orders (not Complete, not archived), most overdue first, with hours since contact.
   - Swipe to record a contact.
3. **Apple Queue**
   - Every open order that needs the Apple skill: Morgan's queue.

**Sheets & pushed screens**

- **New Work Order (sheet):** customer name, phone, email, make, model, problem, a warranty toggle, and the required skill (prefilled from the make). Save is disabled until the required fields are valid.
- **Work Order Detail (pushed from any card):**
  - **"Last update" card** at the top, showing the newest log entry's technician, how long ago it was, and its note. This is the shift handoff view.
  - **Status section:** lane picker, assigned tech picker (qualified techs only), "Escalate to Apple tech" button, and a **Record contact** button with the follow-up status.
  - **Editable fields:** every intake field.
  - **Log:** newest first, with an "Add log entry" field and button. New entries are stamped with the acting tech and the time.
  - **Archive work order** button (red) with a confirmation dialog.
- **Archived (sheet from the Board menu):** archived orders with the date they'll be purged, and a Restore button.
- **Demo caption banner:** pinned to the top of every screen, with Back and Next buttons for the 8 demo steps and a hide toggle.

**A work order's journey**

1. The front desk taps **+** and fills in intake. Saving creates the order in **Ready**, timer green, with a log entry "Work order created".
2. Alex clocks in (PIN), opens it and sets the lane to **In Progress**. This auto-assigns Alex if Alex is qualified, and auto-logs the move. Alex adds a diagnostic log entry.
3. At shift change, Sam opens it, reads the pinned **Last update** card, and adds the next entry.
4. Apple job: **Escalate to Apple tech** sets the required skill to Apple, assigns Morgan, and logs it. The order appears in the Apple Queue.
5. The repair is done. Move to **Contact Owner**, then tap **Record contact**. The timer resets to green and the contact is logged.
6. Move to **Complete**. The timer stops and the card turns grey "Done".
7. A mistake is **Archived**: hidden from the board and queues, and purged 90 days later.

### UI design

The app uses native iOS components with a light **Cougar Tech** brand layer, so it looks professional on video without costing build time.

- **Brand:** navy accent (`#002E5D`), with a wrench-and-laptop SF Symbol in the navigation title area ("Cougar Tech Repair"). A simple navy app icon is generated in the polish step.
- **Board:** native lists. A scrollable lane chip bar shows counts, e.g. "Not Started (2)", with a one-line lane description below.
- **Cards:**
  - A colored stripe on the leading edge shows follow-up status (green `#2E9E5B`, amber `#E8A317`, red `#D64545`, grey when Done).
  - A pill reads, for example, "31h since contact".
  - Badges: SF Symbols for Apple skill (`apple.logo`), warranty (`checkmark.shield`) and assigned tech (`person.fill`).
- **Detail:** the "Last update" card is a tinted rounded box at the top. Record contact is a large prominent button.
- **Caption banner:** dark material bar at the top with ~20pt semibold text, readable at 1080p, and Back / Next buttons. It's attached to the root view *and* to every sheet, so captions stay visible.
- **Live timer:** cards re-render every minute (`TimelineView`), so the colors stay accurate during the demo.

## Lane & timer rules

**Lanes**

- A card moves through the lane picker in detail (any lane to any lane), or by swiping right on the board (one step forward or back).
- Anyone can move any card.
- Every move adds a system log entry: "Moved to <Lane> by <Tech>".
- Moving to **In Progress** auto-assigns the acting tech, but only if that tech has the order's required skill. Otherwise the current owner is kept.

**Follow-up timer**

- **Starts at intake:** `lastContactedAt = createdAt`, so a new order starts green.
- **Resets** only when someone taps **Record contact**. That sets `lastContactedAt = now` and adds the log entry "Contacted customer — <Tech>". Moving lanes or adding notes does **not** reset it.
- **Colors:**
  - Green: under 24h.
  - Amber: 24–48h.
  - Red: over 48h.
  - Grey "Done": in Complete, where the timer stops.
- Completed and archived orders are left out of the Follow-up queue.

## Decisions & edge cases

| # | Question surfaced in grilling | Decision |
|---|---|---|
| 1 | The brief says "phone and/or email". What's required at intake? | **At least one** of phone or email. Save stays disabled until one is filled in. Name, make, model and problem are also required. |
| 2 | When does the follow-up timer start for a brand-new order? | **Intake counts as a contact.** `lastContactedAt = createdAt`, so new orders start green. |
| 3 | What happens to the timer once an order is Complete? | **The timer stops.** The card shows grey "Done" and leaves the follow-up queue. |
| 4 | Can a log entry be edited or deleted after posting? | **Only by its author, and only for 5 minutes. Then it locks** (audit trail). Automatic system entries (moves, contacts, escalations) can never be changed. *Revised during the build; the first answer was "never".* |
| 5 | Can a card move backwards or skip lanes? | **Any lane to any lane** (real shops reopen jobs). Every move is logged, so the history shows it. |
| 6 | Delete or archive a mistaken order? | **Archive**, by swipe or the detail button, with confirmation. Archived orders are hidden from the board and queues, can be restored, and are **purged after 90 days**. |
| 7 | Can an Apple escalation apply to a non-Apple device? | **Escalation is based on skills.** Each technician has skills, and each order has a required skill (prefilled from the make, editable). Any device can be escalated, but only to a tech qualified for it. |
| 8 | Can an order be assigned to a tech without the right skill? | **No.** The assign picker lists only qualified techs. Auto-assign on In Progress is skipped if the acting tech isn't qualified. |
| 9 | How is warranty captured? | A **Yes/No toggle**. If unknown, it defaults to No. It shows as a badge on the card. |
| 10 | Does moving lanes or adding a note reset the follow-up timer? | **No.** Only an explicit **Record contact** resets it, so the 48-hour rule can't be "gamed" by shuffling cards. |
| 11 | The pin board was a shared desk. How do we know who is acting on a shared device? | **Clock in with a 4-digit PIN.** The app opens to "Who's working?", and every log entry, move and contact is stamped with the clocked-in tech. "Clock out" hands the device to the next shift. |
| 12 | How does a tech find out a job was assigned to them? | **"My Jobs" tab with a badge** listing open orders assigned to the clocked-in tech. When Morgan clocks in, the escalated Apple job is right there. (Push notifications are out: they need a server.) |
| 13 | A typed make ("Apples", "mac book") breaks the Apple prefill and reporting. How is the brand captured? | **Brand grid picker** (Apple, Dell, HP, Lenovo, Microsoft, ASUS, Acer, Samsung, Other…). Only "Other" allows typing. Cards show the brand symbol. |
| 14 | "Ready" reads like "ready for pickup". What does the first lane mean? | Renamed to **"Not Started"**: checked in, waiting for a technician. It's still the brief's Ready lane (same stored value), and each lane has a one-line description under the lane bar. |
| 15 | What if a tech taps "Record contact" several times (no signal, double tap)? | Taps within **10 seconds** of the last contact are ignored, so one call is one log entry. A large "Contact recorded" confirmation with a success haptic shows that it worked. *Found in the practice run: three taps had logged three contacts in the same second.* |

**Implementation rules that follow from the decisions above:**
- If an order's required skill changes and the current owner lacks it, the owner is cleared and a log entry is added (keeps #8 true).
- Swipe right on a card shows "◀ previous lane" / "next lane ▶". Swipe left shows Archive. No gesture conflicts.
- Seed times are relative to the moment of seeding. **Reset demo data** reseeds right before recording, so Priya shows amber and Tom shows red on camera.
- The 90-day purge runs at app launch.

## Scope

The build is 45 min. The **In** list must fit in about 35 min.

**In: Required (R1–R6), about 36 min**

| Item | Feature | Min |
|---|---|---|
| Models, VM, seed data (incl. one red and one amber order), caption banner, Reset demo data | setup | 9 |
| Intake form with validation | R1 | 5 |
| Segmented 4-lane board and colored cards | R2, R6 | 6 |
| Detail: edit every field, lane picker | R3 | 6 |
| Archive via swipe and detail button, hidden from board | R4 | 3 |
| Log list, add entry, "Acting as" picker | R5 | 5 |
| Record contact button (timer reset and log) | R6 | 2 |
| **Total** | | **36** |

**Bonus I'll attempt**, ordered by points per minute. Features cap at +6, so the extras are insurance.

| Order | Feature | Tier | Min |
|---|---|---|---|
| 1 | Shift handoff "Last update" card | T2 | 3 |
| 2 | Follow-up queue tab, sorted by most overdue | T2 | 4 |
| 3 | Swipe a card to move it between lanes | T2 | 4 |
| 4 | Assigned technician (auto-assign and qualified picker) | T2 | 4 |
| 5 | Apple escalation and Apple Queue tab (skills-based) | T2 | 8 |
| 6 | Archived list, restore, 90-day purge | polish | 5 |
| 7 | Cougar Tech app icon | delight | 3 |

**Explicitly out:**
- Roles and permissions (e.g. manager-only actions). Login itself was added during the build as PIN clock-in; see Deviations.
- Search and filter.
- Push notifications.
- Email/SMS to customers.
- Camera / QR.
- Metrics.
- TestFlight build, which needs a paid Apple Developer Program membership and App Store Connect setup that don't fit 2 hours.
- Drag and drop between lanes, because swipe already covers the bonus.
- **Manager role** (add or remove technicians, manage assignments), raised during the practice run. Technicians are a fixed list in code for the demo. It would need technicians stored as SwiftData records with skills and PIN, a Manager role at clock-in, and a Team screen to add or remove techs and reassign their open jobs. It's out because it's about 20 min of work after the build window, and the bonus points for extra features are already maxed.

## Build order

1. Models (`WorkOrder`, `LogEntry`, `Lane`, `Skill`, `Technician`) and `WorkOrderViewModel` with user intents.
2. Seed data: Priya (amber, 30h), Tom (red, 3 days), plus one In Progress and one Complete order. Then the demo caption banner and Reset demo data.
3. R2: tabs and the board with segmented lanes and cards with follow-up colors.
4. R1: New Work Order sheet with validation.
5. R3: detail screen with editable fields and lane picker.
6. R5: log list, add entry, "Acting as" picker.
7. R6: Record contact.
8. R4: archive (swipe and button, with confirmation).
9. Check that R1–R6 work in the simulator and survive a relaunch. Then do the Bonus items in order.
10. 8:35: reset demo data and do a dry run of the 8 demo steps.

## Delivery & submission

| Time | What | Who |
|---|---|---|
| 8:35 | Reset demo data. Dry run of the 8 steps. Update Deviations. | Claude |
| ~8:40 | Push the code to a public GitHub repo `aumfreire/cougar-tech-repair` (`gh repo create`). | Claude, after the user OKs it |
| 8:45–8:55 | Record: Simulator → **File → Record Screen**. Tap through the 8 steps with the caption banner's Next button. Stop the recording, which saves an .mp4 to the Desktop. Target 3–5 min. | User |
| by 8:55 | Upload **PLAN.md** and the **.mp4** to Learning Suite, and paste the GitHub link in the submission comment. | User |

**Shipped build (TestFlight):** out of scope. It requires the paid Apple Developer Program and Apple's processing time, which is too risky before 9:00.

## Deviations

- **Lane tabs became a scrollable chip bar instead of a segmented control.** "In Progress (3)" and "Contact Owner (1)" were too long for a 4-segment control on a phone. The chips show the full lane name, an icon and a count. It works the same way: tap to switch lanes.
- **The "Last update" handoff card shows the latest note written by a person, not the latest system entry.** Automatic entries such as "Moved to In Progress" would otherwise hide where the last technician actually left off. System entries still appear in the full log (in grey italics).
- **Edits go through an "Edit" sheet that reuses the intake form, not inline editing.** This keeps the MVVM rule that views never change the model directly: the form fills a `WorkOrderDraft` and the ViewModel applies it, with the same validation as intake. Each edit adds a log entry.
- **Added a Follow-up swipe action, "Contacted", in the queue.** Calls can be recorded straight from the overdue list. It uses the same intent as the button in detail, which resets the timer and logs the contact.
- **Tab badges** show the overdue count (Follow-up) and the Apple job count (Apple Queue), so the shift lead sees problems from any screen.
- **Changes after the practice run (about 7:45–8:05)**, each made to fix a usability problem the run exposed:
  - **"Ready" lane shown as "Not Started"** (edge case #14). It's the same lane, renamed because "Ready" read as "ready for pickup".
  - **"Acting as" picker replaced by clock-in with PIN** (edge case #11). Anyone could pick any name, so log entries couldn't be trusted.
  - **New "My Jobs" tab** (edge case #12). Techs had no way to see work assigned to them.
  - **Free-text make replaced by a brand grid** (edge case #13). Typos like "Apples" broke the Apple-skill prefill.
  - **Phone numbers auto-format as (xxx) xxx-xxxx while typing**, for cleaner, consistent contact info.
  - **Switching tabs returns to that tab's list.** Before, the same record could stay open in several tabs at once, which was confusing.
  - **"Contact recorded" popup** (green check + phone). Record contact gave no visible confirmation before.
  - **Log entries editable or deletable by their author for 5 minutes** (edge case #4 revised). Typos happen right after posting, and the lock keeps the audit trail.
- **Second round of changes (about 8:05–8:15):**
  - **Brand grid shows real brand logos.** Logos come from Simple Icons (CC0 SVGs) for Apple, Dell, HP, Lenovo, ASUS, Acer, Samsung and Android, shown in brand colors. Microsoft and Windows aren't on Simple Icons, so they're drawn in code (Microsoft's four colored squares; a monochrome four-pane window).
  - **New Platform field** (Apple / Windows / Android / Other), prefilled from the brand. Cards show a black-and-white platform icon in the top right, so techs can tell device types apart at a glance (a Samsung could be Windows or Android).
  - **My Jobs is grouped into sections by lane** instead of one mixed list.
  - **Queue cards:** the lane tag moved to the top right, and the "time since contact" pill always stays on one line.
- **The "Contact recorded" confirmation moved into the detail screen** (a centered popup with a phone and check icon, a haptic, and a button that reads "Contacted ✓" for 2 s). The first version, an app-wide toast, didn't appear over the detail screen, and the practice run logged a triple tap (edge case #15).
- **The demo caption banner became a small pill at the bottom of the screen** (tap or ‹ › to change step), and its step is saved. The large top banner covered the navigation bar, and the caption reset to the start when screens changed.
- **The build finished early:** all In and Bonus items were done by about 7:35, against a plan of about 8:20, so no scope was cut.
