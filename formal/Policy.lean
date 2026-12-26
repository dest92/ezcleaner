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

theorem policy_sound (f : Facts) (h : allow f) :
    eligible f.kind f.age ∧ f.checked ∧ f.unchanged ∧ f.confirmed ∧
    f.advanced = admin f.kind ∧ f.elevated = admin f.kind ∧
    (admin f.kind → f.kind ≠ .managed → f.isolated) := by
  simp [allow] at h
  obtain ⟨⟨⟨⟨⟨⟨ha,hb⟩,hc⟩,hd⟩,he⟩,hf⟩,hg⟩ := h
  refine ⟨ha,hb,hc,hd,he,hf,fun a k => ?_⟩
  simpa [a,k] using hg

theorem age_sound (k : Kind) (a : Age) : eligible k a = true ↔
    ((k = .temp ∨ k = .adminTemp) ∧ a = .week) ∨
    ((k = .cache ∨ k = .adminFile) ∧ (a = .recent ∨ a = .week)) ∨
    (k = .managed ∧ a = .unused) := by
  cases k <;> cases a <;> decide

-- A trusted record belongs to one setting, scope, user and view.
structure Value where
  nativeType : Nat
  bytes : List UInt8
  deriving DecidableEq

abbrev Image := Option Value

structure Record where
  before : Image
  after : Image

inductive UndoResult where
  | restore (value : Image)
  | refuse

def undo (r : Record) (live : Image) (trusted confirmed : Bool) : UndoResult :=
  if trusted && confirmed && decide (live = r.after) then .restore r.before else .refuse

theorem undo_exact (r : Record) (live : Image) (trusted confirmed : Bool) :
    (trusted ∧ confirmed ∧ live = r.after ∧ undo r live trusted confirmed = .restore r.before) ∨
    (¬ (trusted ∧ confirmed ∧ live = r.after) ∧ undo r live trusted confirmed = .refuse) := by
  unfold undo
  split <;> simp_all [and_assoc]

-- Only a successful precondition check can produce a record for the new image.
def applyChange (live expected target : Image) (ready : Bool) : Option (Record × Image) :=
  if ready && decide (live = expected) then some (⟨live,target⟩,target) else none

theorem round_trip {live expected target after : Image} {ready : Bool} {r : Record}
    (h : applyChange live expected target ready = some (r,after))
    (current : Image) (trusted confirmed : Bool) :
    ready ∧ live = expected ∧ after = target ∧
    ((current = target ∧ trusted ∧ confirmed ∧ undo r current trusted confirmed = .restore live) ∨
      undo r current trusted confirmed = .refuse) := by
  simp [applyChange] at h
  obtain ⟨⟨ok,eq⟩,hr,ha⟩ := h
  subst r
  refine ⟨ok,eq,ha.symm,?_⟩
  rcases undo_exact ⟨live,target⟩ current trusted confirmed with yes | no
  · exact .inl ⟨yes.2.2.1,yes.1,yes.2.1,yes.2.2.2⟩
  · exact .inr no.2
