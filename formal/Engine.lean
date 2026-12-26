import Policy

-- Slots denote exact names. IDs denote volume/object pairs, independent of slots.
inductive Form where
  | file | emptyDir | dir | reparse
  deriving DecidableEq

structure Meta where
  parent : Nat
  form : Form
  links : Nat
  guarded : Bool
  busy : Bool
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

structure Row where
  path : Path
  saved : Obj
  scannedAt : Nat

structure Context where
  now : Nat
  advanced : Bool
  elevated : Bool
  isolated : Bool

def age (now : Nat) (m : Meta) : Age :=
  let newest := max m.created (max m.written m.changed)
  if newest > now then .invalid else if now - newest ≥ 604800 then .week else .recent

abbrev Folder (d : Obj) (expected : Nat) : Prop :=
  d.id = expected ∧ d.info.form = .dir ∧ d.info.guarded = false ∧
  d.evidence = some true ∧ d.info.busy = false ∧ d.info.links = 1

-- A proof must end at a live catalog directory, even for direct children.
inductive Under (c : Catalog) (fs : FS) (k : Kind) : Nat → List Hop → Prop where
  | root : fs h.slot = some d → Folder d h.id → c h.id = some k → Under c fs k h.id [h]
  | via : fs h.slot = some d → Folder d h.id → Under c fs k d.info.parent rest →
          Under c fs k h.id (h :: rest)

def chain (c : Catalog) (fs : FS) (k : Kind) (parent : Nat) : List Hop → Bool
  | [] => false
  | h :: rest =>
    match fs h.slot with
    | none => false
    | some d => decide (parent = h.id ∧ Folder d h.id) &&
      (if rest.isEmpty then decide (c h.id = some k)
       else chain c fs k d.info.parent rest)

theorem chain_sound (c : Catalog) (fs : FS) (k : Kind) (p : Nat) (hs : List Hop)
    (ok : chain c fs k p hs) : Under c fs k p hs := by
  induction hs generalizing p with
  | nil => contradiction
  | cons h rest ih =>
    simp only [chain] at ok
    split at ok
    · contradiction
    next d found =>
      simp only [Bool.and_eq_true, decide_eq_true_eq] at ok
      obtain ⟨⟨rfl,good⟩,tail⟩ := ok
      cases rest with
      | nil => exact .root found good (of_decide_eq_true tail)
      | cons _ _ => exact .via found good (ih _ tail)

abbrev Clear (c : Catalog) (r : Row) (o : Obj) : Prop :=
  o.evidence = some true ∧ o.info.guarded = false ∧ o.info.busy = false ∧
  (o.info.form = .file ∨ o.info.form = .emptyDir) ∧ c o.id = none ∧ r.path.kind ≠ .managed

def checked (c : Catalog) (fs : FS) (r : Row) (o : Obj) : Bool :=
  decide (Clear c r o) && decide (o.info.links = 1) &&
    chain c fs r.path.kind o.info.parent r.path.parents

def facts (c : Catalog) (fs : FS) (ctx : Context) (r : Row) (o : Obj)
    (confirmed : Bool) : Facts :=
  ⟨r.path.kind, age ctx.now o.info, ctx.advanced, ctx.elevated,
   checked c fs r o && decide (r.scannedAt ≤ ctx.now),
   decide (o.id = r.saved.id ∧ o.info = r.saved.info ∧ o.evidence = r.saved.evidence),
   confirmed, ctx.isolated⟩

def candidate (c : Catalog) (fs : FS) (now : Nat) (p : Path) : Option Row := do
  let o ← fs p.slot
  let r := Row.mk p o now
  if checked c fs r o && eligible p.kind (age now o.info) then some r else none

def scan (c : Catalog) (fs : FS) (now : Nat) (paths : List Path) : List Row :=
  paths.filterMap (candidate c fs now)

theorem scan_origin {c : Catalog} {fs : FS} {now : Nat} {ps : List Path} {r : Row}
    (h : r ∈ scan c fs now ps) :
    fs r.path.slot = some r.saved ∧ checked c fs r r.saved ∧
    r.scannedAt = now ∧ eligible r.path.kind (age now r.saved.info) := by
  obtain ⟨p,_,hp⟩ := List.mem_filterMap.mp h
  unfold candidate at hp
  cases he : fs p.slot with
  | none => simp [he] at hp
  | some o =>
    simp [he] at hp
    obtain ⟨⟨a,b⟩,rfl⟩ := hp
    exact ⟨he,a,rfl,b⟩

def attempt (c : Catalog) (fs : FS) (ctx : Context) (r : Row) (confirmed : Bool) : Bool :=
  match fs r.path.slot with
  | none => false
  | some o => allow (facts c fs ctx r o confirmed)

theorem failed_check {c : Catalog} {fs : FS} {ctx : Context} {r : Row} {o : Obj} {b : Bool}
    (found : fs r.path.slot = some o) (bad : o.evidence ≠ some true ∨ checked c fs r o = false) :
    attempt c fs ctx r b = false := by
  have fail : checked c fs r o = false := by
    rcases bad with h | h
    · simp [checked, Clear, h]
    · exact h
  simp [attempt, found, facts, allow, fail]

structure Safe (c : Catalog) (fs : FS) (ctx : Context) (r : Row) : Prop where
  identical : fs r.path.slot = some r.saved
  underRoot : Under c fs r.path.kind r.saved.info.parent r.path.parents
  clear : Clear c r r.saved
  clock : r.scannedAt ≤ ctx.now
  single : r.saved.info.links = 1
  oldEnough : eligible r.path.kind (age ctx.now r.saved.info)
  authorized : ctx.advanced = admin r.path.kind ∧ ctx.elevated = admin r.path.kind
  isolated : admin r.path.kind → ctx.isolated

theorem attempt_safe {c : Catalog} {fs : FS} {ctx : Context} {r : Row} {b : Bool}
    (h : attempt c fs ctx r b) : b ∧ Safe c fs ctx r := by
  unfold attempt at h
  split at h
  · contradiction
  next o found =>
    obtain ⟨a,ok,same,yes,route,token,iso⟩ := policy_sound _ h
    simp only [facts, decide_eq_true_eq] at same
    have eq : o = r.saved := by
      change Obj.mk o.id o.info o.evidence = _
      rw [same.1, same.2.1, same.2.2]
    subst o
    simp only [facts, checked, Bool.and_eq_true, decide_eq_true_eq] at ok
    obtain ⟨⟨⟨clear,links⟩,path⟩,clock⟩ := ok
    exact ⟨yes, found, chain_sound _ _ _ _ _ path, clear, clock, links, a, ⟨route,token⟩,
      fun ha => iso ha clear.2.2.2.2.2⟩

theorem week_cutoff (now : Nat) (m : Meta) :
    age now m = .week ↔ max m.created (max m.written m.changed) + 604800 ≤ now := by
  simp only [age]
  split
  · simp; omega
  · split <;> simp <;> omega

theorem missing_skip {c : Catalog} {fs : FS} {ctx : Context} {r : Row} {b : Bool}
    (missing : fs r.path.slot = none) : attempt c fs ctx r b = false := by
  simp [attempt,missing]
