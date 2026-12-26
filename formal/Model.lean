-- The v1 decision model. Definitions only: Proofs.lean holds the theorems and
-- Witness.lean the concrete cases. check.blood weakens this file line by line.

inductive Kind where
  | temp | cache | adminTemp | adminFile | managed
  deriving DecidableEq

inductive Age where
  | invalid | recent | week | unused
  deriving DecidableEq

structure Facts where
  kind : Kind
  age : Age
  advanced : Bool
  elevated : Bool
  checked : Bool
  unchanged : Bool
  confirmed : Bool
  isolated : Bool

def eligible (k : Kind) (a : Age) : Bool :=
  match k with
  | .temp | .adminTemp => decide (a = .week)
  | .cache | .adminFile => decide (a = .week ∨ a = .recent)
  | .managed => decide (a = .unused)

def admin (k : Kind) : Bool := decide (k ≠ .temp ∧ k ≠ .cache)

def allow (f : Facts) : Bool :=
  eligible f.kind f.age && f.checked && f.unchanged && f.confirmed &&
  decide (f.advanced = admin f.kind) && decide (f.elevated = admin f.kind) &&
  (!admin f.kind || decide (f.kind = .managed) || f.isolated)

-- One reversible setting. A trusted record belongs to one setting and user.
structure Value where
  nativeType : Nat
  bytes : List UInt8
  deriving DecidableEq

abbrev Image := Option Value

structure Record where
  before : Image
  after : Image
  deriving DecidableEq

inductive UndoResult where
  | restore (value : Image)
  | refuse
  deriving DecidableEq

def undo (r : Record) (live : Image) (trusted confirmed : Bool) : UndoResult :=
  if trusted && confirmed && decide (live = r.after) then .restore r.before else .refuse

def applyChange (live expected target : Image) (ready : Bool) : Option (Record × Image) :=
  if ready && decide (live = expected) then some (⟨live,target⟩,target) else none

-- Slots denote exact names. IDs denote volume and object, whatever the name.
inductive Form where
  | file | emptyDir | dir | reparse
  deriving DecidableEq

-- Times are whole seconds. Zero means the time is missing.
structure Meta where
  parent : Nat
  form : Form
  links : Nat
  guarded : Bool
  size : Nat
  created : Nat
  written : Nat
  changed : Nat
  attrs : Nat
  deriving DecidableEq

structure Obj where
  id : Nat
  info : Meta
  evidence : Option Bool  -- all remaining checks, none means unknown
  busy : Bool             -- only known at clean time, so never compared
  deriving DecidableEq

abbrev FS := Nat → Option Obj
abbrev Catalog := Nat → Option Kind

structure Hop where
  slot : Nat
  id : Nat

structure Path where
  slot : Nat
  parents : List Hop  -- immediate parent first, root last
  kind : Kind
  group : List Nat    -- for Temp, every slot of its first-level folder

-- Milliseconds of UTC and of the monotonic counter.
structure Clock where
  utc : Nat
  ticks : Nat

structure Row where
  path : Path
  saved : Obj
  scanned : Clock  -- the sample taken when the scan started

structure Context where
  clock : Clock
  advanced : Bool
  elevated : Bool
  isolated : Bool

def age (now : Nat) (m : Meta) : Age :=
  let newest := max m.created (max m.written m.changed)
  if m.created = 0 ∨ m.written = 0 ∨ m.changed = 0 then .invalid
  else if newest > now then .invalid
  else if now - newest ≥ 604800 then .week else .recent

def Clock.age (k : Clock) (m : Meta) : Age := _root_.age (k.utc / 1000) m

def steady (a b : Clock) : Bool :=
  decide (a.utc ≤ b.utc) && decide (a.ticks ≤ b.ticks) &&
  decide (b.utc - a.utc ≤ b.ticks - a.ticks + 1000) &&
  decide (b.ticks - a.ticks ≤ b.utc - a.utc + 1000)

def folder (d : Obj) (expected : Nat) : Bool :=
  decide (d.id = expected) &&
  decide (d.info.form = .dir) &&
  decide (d.info.guarded = false) &&
  decide (d.evidence = some true) &&
  decide (d.info.links = 1)

-- Every hop is the directory the scan saw and the last one is a catalog root.
def chain (c : Catalog) (fs : FS) (k : Kind) (parent : Nat) : List Hop → Bool
  | [] => false
  | h :: rest =>
    match fs h.slot with
    | none => false
    | some d => decide (parent = h.id) && folder d h.id &&
      (match rest with
       | [] => decide (c h.id = some k)
       | _ => chain c fs k d.info.parent rest)

def clear (c : Catalog) (r : Row) (o : Obj) : Bool :=
  decide (o.evidence = some true) &&
  decide (o.info.guarded = false) &&
  decide (o.info.form = .file ∨ o.info.form = .emptyDir) &&
  decide (o.info.links = 1) &&
  decide (c o.id = none) &&
  decide (r.path.kind ≠ .managed)

def checked (c : Catalog) (fs : FS) (r : Row) (o : Obj) : Bool :=
  clear c r o && chain c fs r.path.kind o.info.parent r.path.parents

-- Contention is tested when cleaning, never while scanning.
def free (fs : FS) (r : Row) (o : Obj) : Bool :=
  !o.busy &&
  r.path.parents.all fun h => match fs h.slot with
    | none => false
    | some d => !d.busy

def facts (c : Catalog) (fs : FS) (x : Context) (r : Row) (o : Obj)
    (confirmed : Bool) : Facts :=
  ⟨r.path.kind, r.scanned.age o.info, x.advanced, x.elevated,
   checked c fs r o && free fs r o && steady r.scanned x.clock,
   decide (o.id = r.saved.id) && decide (o.info = r.saved.info) && decide (o.evidence = r.saved.evidence),
   confirmed, x.isolated⟩

def calm (fs : FS) (k : Clock) (slot : Nat) : Bool :=
  match fs slot with
  | none => false
  | some o =>
    decide (o.evidence = some true) &&
    decide (o.info.guarded = false) &&
    decide (o.info.form ≠ .reparse) &&
    decide (o.info.links = 1) &&
    decide (k.age o.info = .week)

def candidate (c : Catalog) (fs : FS) (k : Clock) (p : Path) : Option Row := do
  let o ← fs p.slot
  let r := Row.mk p o k
  if checked c fs r o && eligible p.kind (k.age o.info) &&
    (decide (p.kind ≠ .temp) || p.group.all (calm fs k)) then some r else none

def scan (c : Catalog) (fs : FS) (k : Clock) (paths : List Path) : List Row :=
  paths.filterMap (candidate c fs k)

def attempt (c : Catalog) (fs : FS) (x : Context) (r : Row) (confirmed : Bool) : Bool :=
  match fs r.path.slot with
  | none => false
  | some o => allow (facts c fs x r o confirmed)

structure State where
  fs : FS
  epoch : Nat
  shown : Option (List Row)
  todo : List Row

inductive Cmd where
  | showRows (start stop : Clock) (paths : List Path)  -- samples around the scan
  | confirm (ticket : Nat)
  | clean (x : Context)
  | env (replacement : FS)
  | reset  -- crash and restart, cancellation, expiry or invalidation

def idle (fs : FS) (epoch : Nat) : State := ⟨fs, epoch, none, []⟩

def erase (fs : FS) (slot : Nat) : FS := fun x => if x = slot then none else fs x

def step (c : Catalog) (s : State) : Cmd → State
  | .showRows k e paths =>
    ⟨s.fs, s.epoch + 1, if steady k e then some (scan c s.fs k paths) else none, []⟩
  | .confirm n =>
    let rows := if n = s.epoch then s.shown.getD [] else []
    ⟨s.fs, s.epoch + 1, none, rows⟩
  | .env fs => { s with fs }
  | .reset => idle s.fs (s.epoch + 1)
  | .clean x =>
    match s.todo with
    | [] => s
    | r :: rest =>
      let fs := if attempt c s.fs x r true then erase s.fs r.path.slot else s.fs
      { s with fs, todo := rest }

-- Most recent command first. No bound on history, file systems or ticket numbers.
def run (c : Catalog) (start : State) : List Cmd → State
  | [] => start
  | cmd :: xs => step c (run c start xs) cmd
