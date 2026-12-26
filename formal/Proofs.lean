import Model

-- Theorems about Model.lean. Every condition is written out in plain fields. No
-- statement uses `clear`, `folder`, `free`, `steady` or `calm`, so weakening one
-- of those guards breaks a proof instead of quietly weakening the promise.

theorem policy_sound (f : Facts) (h : allow f) :
    eligible f.kind f.age ∧ f.checked ∧ f.unchanged ∧ f.confirmed ∧
    f.advanced = admin f.kind ∧ f.elevated = admin f.kind ∧
    (admin f.kind → f.kind ≠ .managed → f.isolated) := by
  simp [allow] at h
  obtain ⟨⟨⟨⟨⟨⟨ha,hb⟩,hc⟩,hd⟩,he⟩,hf⟩,hg⟩ := h
  refine ⟨ha,hb,hc,hd,he,hf,fun a k => ?_⟩
  simpa [a,k] using hg

-- v1 has only these two kinds, and they are never allowed with elevation.
theorem v1_unelevated (f : Facts) (h : allow f) (v1 : f.kind = .temp ∨ f.kind = .cache) :
    f.advanced = false ∧ f.elevated = false := by
  obtain ⟨_,_,_,_,a,e,_⟩ := policy_sound f h
  rcases v1 with k | k <;> simp_all [admin]

theorem age_sound (k : Kind) (a : Age) : eligible k a = true ↔
    ((k = .temp ∨ k = .adminTemp) ∧ a = .week) ∨
    ((k = .cache ∨ k = .adminFile) ∧ (a = .recent ∨ a = .week)) ∨
    (k = .managed ∧ a = .unused) := by
  cases k <;> cases a <;> decide

theorem age_week (now : Nat) (m : Meta) : age now m = .week ↔
    (m.created ≠ 0 ∧ m.written ≠ 0 ∧ m.changed ≠ 0) ∧ m.created + 604800 ≤ now ∧
    m.written + 604800 ≤ now ∧ m.changed + 604800 ≤ now := by
  simp only [age]
  split
  · simp; omega
  · split
    · simp; omega
    · split <;> simp <;> omega

theorem age_invalid (now : Nat) (m : Meta) : age now m = .invalid ↔
    m.created = 0 ∨ m.written = 0 ∨ m.changed = 0 ∨
    now < m.created ∨ now < m.written ∨ now < m.changed := by
  simp only [age]
  split
  · simp; omega
  · split
    · simp; omega
    · split <;> simp <;> omega

theorem undo_exact (r : Record) (live : Image) (trusted confirmed : Bool) :
    (trusted ∧ confirmed ∧ live = r.after ∧ undo r live trusted confirmed = .restore r.before) ∨
    (¬ (trusted ∧ confirmed ∧ live = r.after) ∧ undo r live trusted confirmed = .refuse) := by
  unfold undo
  split <;> simp_all [and_assoc]

-- After a successful change, undo restores the old image exactly when it may, and
-- refuses exactly when it may not.
theorem round_trip {live expected target after : Image} {ready : Bool} {r : Record}
    (h : applyChange live expected target ready = some (r,after))
    (current : Image) (trusted confirmed : Bool) :
    ready ∧ live = expected ∧ after = target ∧
    ((current = target ∧ trusted ∧ confirmed) → undo r current trusted confirmed = .restore live) ∧
    (¬ (current = target ∧ trusted ∧ confirmed) → undo r current trusted confirmed = .refuse) := by
  simp [applyChange] at h
  obtain ⟨⟨ok,eq⟩,hr,ha⟩ := h
  subst r
  refine ⟨ok,eq,ha.symm,?_,?_⟩
  · rintro ⟨rfl,t,u⟩; simp [undo,t,u]
  · intro no
    rcases undo_exact ⟨live,target⟩ current trusted confirmed with yes | no'
    · exact (no ⟨yes.2.2.1,yes.1,yes.2.1⟩).elim
    · exact no'.2

-- The hops lead from the target's parent, link by link, to a catalog root.
inductive Under (c : Catalog) (fs : FS) (k : Kind) : Nat → List Hop → Prop where
  | root : fs h.slot = some d → c h.id = some k → Under c fs k h.id [h]
  | via : fs h.slot = some d → Under c fs k d.info.parent rest → Under c fs k h.id (h :: rest)

theorem chain_sound (c : Catalog) (fs : FS) (k : Kind) (p : Nat) (hs : List Hop)
    (ok : chain c fs k p hs) : Under c fs k p hs ∧ ∀ h, h ∈ hs → ∃ d, fs h.slot = some d ∧
      d.id = h.id ∧ d.info.form = .dir ∧ d.info.guarded = false ∧
      d.evidence = some true ∧ d.info.links = 1 := by
  induction hs generalizing p with
  | nil => simp [chain] at ok
  | cons h rest ih =>
    simp only [chain] at ok
    split at ok
    · contradiction
    next d found =>
      simp only [folder, Bool.and_eq_true, decide_eq_true_eq] at ok
      obtain ⟨⟨rfl,⟨⟨⟨⟨a,b⟩,g⟩,e⟩,l⟩⟩,tail⟩ := ok
      have here : ∃ d, fs h.slot = some d ∧ d.id = h.id ∧ d.info.form = .dir ∧
        d.info.guarded = false ∧ d.evidence = some true ∧ d.info.links = 1 := ⟨d,found,a,b,g,e,l⟩
      cases rest with
      | nil => exact ⟨.root found (by simpa using tail), by simpa using here⟩
      | cons q qs =>
        have next := ih _ (by simpa using tail)
        refine ⟨.via found next.1, fun x hx => ?_⟩
        rcases List.mem_cons.mp hx with rfl | hx
        · exact here
        · exact next.2 x hx

-- Everything that is true of an object at the moment it is deleted.
structure Safe (c : Catalog) (fs : FS) (x : Context) (r : Row) (o : Obj) : Prop where
  found : fs r.path.slot = some o
  sameId : o.id = r.saved.id
  sameInfo : o.info = r.saved.info
  verified : o.evidence = some true
  unguarded : o.info.guarded = false
  idle : o.busy = false
  shape : o.info.form = .file ∨ o.info.form = .emptyDir
  single : o.info.links = 1
  notRoot : c o.id = none
  dated : o.info.created ≠ 0 ∧ o.info.written ≠ 0 ∧ o.info.changed ≠ 0
  -- Ages are measured from the start of the scan, never from the time of cleaning.
  past : o.info.created ≤ r.scanned.utc / 1000 ∧ o.info.written ≤ r.scanned.utc / 1000 ∧
    o.info.changed ≤ r.scanned.utc / 1000
  week : r.path.kind = .temp → o.info.created + 604800 ≤ r.scanned.utc / 1000 ∧
    o.info.written + 604800 ≤ r.scanned.utc / 1000 ∧ o.info.changed + 604800 ≤ r.scanned.utc / 1000
  under : Under c fs r.path.kind o.info.parent r.path.parents
  parents : ∀ h, h ∈ r.path.parents → ∃ d, fs h.slot = some d ∧ d.id = h.id ∧
    d.info.form = .dir ∧ d.info.guarded = false ∧ d.evidence = some true ∧
    d.info.links = 1 ∧ d.busy = false
  noRollback : r.scanned.utc ≤ x.clock.utc ∧ r.scanned.ticks ≤ x.clock.ticks
  noJump : x.clock.utc - r.scanned.utc ≤ x.clock.ticks - r.scanned.ticks + 1000 ∧
    x.clock.ticks - r.scanned.ticks ≤ x.clock.utc - r.scanned.utc + 1000
  unelevated : r.path.kind = .temp ∨ r.path.kind = .cache → x.elevated = false ∧ x.advanced = false

theorem attempt_safe {c : Catalog} {fs : FS} {x : Context} {r : Row} {b : Bool}
    (h : attempt c fs x r b) : b ∧ ∃ o, Safe c fs x r o := by
  unfold attempt at h
  split at h
  · contradiction
  next o found =>
    have v1 := v1_unelevated _ h
    obtain ⟨a,ok,same,yes,_⟩ := policy_sound _ h
    simp only [facts, Bool.and_eq_true, decide_eq_true_eq] at same
    simp only [facts, checked, clear, free, steady, Bool.and_eq_true, decide_eq_true_eq,
      Bool.not_eq_true', List.all_eq_true] at ok
    obtain ⟨⟨⟨⟨⟨⟨⟨⟨ev,gu⟩,fo⟩,li⟩,ro⟩,_⟩,path⟩,bu,pb⟩,⟨⟨u,t⟩,j⟩,j'⟩ := ok
    have ⟨un,ps⟩ := chain_sound _ _ _ _ _ path
    have valid : r.scanned.age o.info ≠ .invalid := by
      intro bad
      simp only [facts, bad] at a
      revert a; cases r.path.kind <;> decide
    have dates := mt (age_invalid (r.scanned.utc / 1000) o.info).mpr valid
    refine ⟨yes,o,found,same.1.1,same.1.2,ev,gu,bu,fo,li,ro,by omega,by omega,?_,un,?_,⟨u,t⟩,⟨j,j'⟩,
      fun k => (v1 k).symm⟩
    · intro k
      have w : r.scanned.age o.info = .week := by simpa [facts, k, eligible] using a
      exact ((age_week _ _).mp w).2
    · intro h hm
      obtain ⟨d,fd,rest⟩ := ps h hm
      have nb := pb h hm
      simp only [fd, Bool.not_eq_true'] at nb
      exact ⟨d,fd,rest.1,rest.2.1,rest.2.2.1,rest.2.2.2.1,rest.2.2.2.2,nb⟩

-- One theorem per forbidden state of the target `o`, whatever the row says.
section refusals
variable {c : Catalog} {fs : FS} {x : Context} {r : Row} {b : Bool} {o : Obj}

theorem missing_skip (gone : fs r.path.slot = none) : attempt c fs x r b = false := by
  simp [attempt,gone]

theorem refuse (found : fs r.path.slot = some o) (bad : ¬ Safe c fs x r o) :
    attempt c fs x r b = false := by
  refine Bool.eq_false_iff.mpr fun h => ?_
  obtain ⟨_,o',s⟩ := attempt_safe h
  exact bad (Option.some.inj (found.symm.trans s.found) ▸ s)

theorem future_skip (found : fs r.path.slot = some o) (bad : r.scanned.utc / 1000 < o.info.created ∨
    r.scanned.utc / 1000 < o.info.written ∨ r.scanned.utc / 1000 < o.info.changed) :
    attempt c fs x r b = false := refuse found fun s => by have := s.past; omega

theorem undated_skip (found : fs r.path.slot = some o)
    (bad : o.info.created = 0 ∨ o.info.written = 0 ∨ o.info.changed = 0) :
    attempt c fs x r b = false := refuse found fun s => by have := s.dated; omega

theorem recent_skip (found : fs r.path.slot = some o) (temp : r.path.kind = .temp)
    (bad : r.scanned.utc / 1000 < o.info.created + 604800 ∨
      r.scanned.utc / 1000 < o.info.written + 604800 ∨ r.scanned.utc / 1000 < o.info.changed + 604800) :
    attempt c fs x r b = false := refuse found fun s => by have := s.week temp; omega

theorem guarded_skip (found : fs r.path.slot = some o) (bad : o.info.guarded = true) :
    attempt c fs x r b = false := refuse found fun s => by simp [s.unguarded] at bad

theorem busy_skip (found : fs r.path.slot = some o) (bad : o.busy = true) :
    attempt c fs x r b = false := refuse found fun s => by simp [s.idle] at bad

theorem link_skip (found : fs r.path.slot = some o) (bad : o.info.form = .reparse) :
    attempt c fs x r b = false := refuse found fun s => by simpa [bad] using s.shape

theorem full_folder_skip (found : fs r.path.slot = some o) (bad : o.info.form = .dir) :
    attempt c fs x r b = false := refuse found fun s => by simpa [bad] using s.shape

theorem hard_link_skip (found : fs r.path.slot = some o) (bad : o.info.links ≠ 1) :
    attempt c fs x r b = false := refuse found fun s => bad s.single

theorem unknown_skip (found : fs r.path.slot = some o) (bad : o.evidence ≠ some true) :
    attempt c fs x r b = false := refuse found fun s => bad s.verified

theorem root_skip (found : fs r.path.slot = some o) (bad : c o.id ≠ none) :
    attempt c fs x r b = false := refuse found fun s => bad s.notRoot

theorem replaced_skip (found : fs r.path.slot = some o)
    (bad : o.id ≠ r.saved.id ∨ o.info ≠ r.saved.info) :
    attempt c fs x r b = false := refuse found fun s => bad.elim (· s.sameId) (· s.sameInfo)

theorem lost_ancestor_skip {h : Hop} (hop : h ∈ r.path.parents) (bad : fs h.slot = none) :
    attempt c fs x r b = false := by
  refine Bool.eq_false_iff.mpr fun a => ?_
  obtain ⟨_,_,s⟩ := attempt_safe a
  obtain ⟨d,fd,_⟩ := s.parents h hop
  simp [bad] at fd

theorem bad_ancestor_skip {h : Hop} {d : Obj} (hop : h ∈ r.path.parents) (there : fs h.slot = some d)
    (bad : d.id ≠ h.id ∨ d.info.form ≠ .dir ∨ d.info.guarded = true ∨ d.evidence ≠ some true ∨
      d.info.links ≠ 1 ∨ d.busy = true) : attempt c fs x r b = false := by
  refine Bool.eq_false_iff.mpr fun a => ?_
  obtain ⟨_,_,s⟩ := attempt_safe a
  obtain ⟨d',fd,p⟩ := s.parents h hop
  obtain rfl := Option.some.inj (there.symm.trans fd)
  simp_all

theorem clock_skip (bad : x.clock.utc < r.scanned.utc ∨ x.clock.ticks < r.scanned.ticks ∨
    x.clock.ticks - r.scanned.ticks + 1000 < x.clock.utc - r.scanned.utc ∨
    x.clock.utc - r.scanned.utc + 1000 < x.clock.ticks - r.scanned.ticks) :
    attempt c fs x r b = false := by
  refine Bool.eq_false_iff.mpr fun a => ?_
  obtain ⟨_,_,s⟩ := attempt_safe a
  have := s.noRollback; have := s.noJump; omega

theorem elevated_skip (v1 : r.path.kind = .temp ∨ r.path.kind = .cache) (bad : x.elevated = true) :
    attempt c fs x r b = false := by
  refine Bool.eq_false_iff.mpr fun a => ?_
  obtain ⟨_,_,s⟩ := attempt_safe a
  simp [(s.unelevated v1).1] at bad

theorem unconfirmed_skip : attempt c fs x r false = false :=
  Bool.eq_false_iff.mpr fun a => by simpa using (attempt_safe a).1
end refusals

-- What is true of every row of a preview. Contention is not tested while scanning.
structure Listed (c : Catalog) (fs : FS) (k : Clock) (r : Row) : Prop where
  verified : r.saved.evidence = some true
  unguarded : r.saved.info.guarded = false
  shape : r.saved.info.form = .file ∨ r.saved.info.form = .emptyDir
  single : r.saved.info.links = 1
  notRoot : c r.saved.id = none
  unmanaged : r.path.kind ≠ .managed
  under : Under c fs r.path.kind r.saved.info.parent r.path.parents
  parents : ∀ h, h ∈ r.path.parents → ∃ d, fs h.slot = some d ∧ d.id = h.id ∧
    d.info.form = .dir ∧ d.info.guarded = false ∧ d.evidence = some true ∧ d.info.links = 1
  dated : r.saved.info.created ≠ 0 ∧ r.saved.info.written ≠ 0 ∧ r.saved.info.changed ≠ 0
  past : r.saved.info.created ≤ k.utc / 1000 ∧ r.saved.info.written ≤ k.utc / 1000 ∧
    r.saved.info.changed ≤ k.utc / 1000
  week : r.path.kind = .temp ∨ r.path.kind = .adminTemp →
    r.saved.info.created + 604800 ≤ k.utc / 1000 ∧
    r.saved.info.written + 604800 ≤ k.utc / 1000 ∧ r.saved.info.changed + 604800 ≤ k.utc / 1000
  group : r.path.kind = .temp → ∀ m, m ∈ r.path.group → ∃ o, fs m = some o ∧
    o.evidence = some true ∧ o.info.guarded = false ∧ o.info.form ≠ .reparse ∧ o.info.links = 1 ∧
    (o.info.created ≠ 0 ∧ o.info.written ≠ 0 ∧ o.info.changed ≠ 0) ∧
    o.info.created + 604800 ≤ k.utc / 1000 ∧ o.info.written + 604800 ≤ k.utc / 1000 ∧
    o.info.changed + 604800 ≤ k.utc / 1000

theorem scan_origin {c : Catalog} {fs : FS} {k : Clock} {ps : List Path} {r : Row}
    (h : r ∈ scan c fs k ps) : fs r.path.slot = some r.saved ∧ r.scanned = k ∧ Listed c fs k r := by
  obtain ⟨p,_,hp⟩ := List.mem_filterMap.mp h
  unfold candidate at hp
  cases he : fs p.slot with
  | none => simp [he] at hp
  | some o =>
    simp only [he, Option.bind_eq_bind, Option.bind_some, Option.ite_none_right_eq_some,
      Option.some.injEq] at hp
    obtain ⟨ok,rfl⟩ := hp
    simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, List.all_eq_true] at ok
    obtain ⟨⟨seen,old⟩,grp⟩ := ok
    simp only [checked, clear, Bool.and_eq_true, decide_eq_true_eq] at seen
    obtain ⟨⟨⟨⟨⟨⟨ev,gu⟩,fo⟩,li⟩,ro⟩,ma⟩,path⟩ := seen
    have ⟨un,ps⟩ := chain_sound _ _ _ _ _ path
    have valid : k.age o.info ≠ .invalid := by
      intro bad; rw [bad] at old; revert old; cases p.kind <;> decide
    have dates := mt (age_invalid (k.utc / 1000) o.info).mpr valid
    refine ⟨he,rfl,ev,gu,fo,li,ro,ma,un,ps,by simp only; omega,by simp only; omega,?_,?_⟩
    · intro temp
      have w : k.age o.info = .week := by
        rcases temp with t | t <;> simp only at t <;> simpa [t,eligible] using old
      exact ((age_week _ _).mp w).2
    · intro temp m mem
      have q := grp.resolve_left (fun no => no temp) m mem
      unfold calm at q
      split at q
      · contradiction
      next g fg =>
        simp only [Bool.and_eq_true, decide_eq_true_eq] at q
        have w := (age_week _ _).mp q.2
        exact ⟨g,fg,q.1.1.1.1,q.1.1.1.2,q.1.1.2,q.1.2,w.1,w.2⟩

-- The clock check at the end of a scan, in plain terms.
def InStep (a b : Clock) : Prop := a.utc ≤ b.utc ∧ a.ticks ≤ b.ticks ∧
  b.utc - a.utc ≤ b.ticks - a.ticks + 1000 ∧ b.ticks - a.ticks ≤ b.utc - a.utc + 1000

theorem bad_scan_clock (c : Catalog) (s : State) (k e : Clock) (ps : List Path)
    (bad : ¬ InStep k e) : (step c s (.showRows k e ps)).shown = none := by
  have off : steady k e = false := by
    refine Bool.eq_false_iff.mpr fun h => bad ?_
    simp only [steady, Bool.and_eq_true, decide_eq_true_eq] at h
    exact ⟨h.1.1.1,h.1.1.2,h.1.2,h.2⟩
  simp [step,off]

-- For a handler item, isolation never changes the answer.
theorem managed_isolation (f : Facts) (h : f.kind = .managed) (b : Bool) :
    allow { f with isolated := b } = allow f := by simp [allow, h]

def Displayed (c : Catalog) (start : State) (xs : List Cmd) (t : Nat) (rs : List Row) : Prop :=
  ∃ later earlier k e paths, xs = later ++ .showRows k e paths :: earlier ∧ InStep k e ∧
    t = (run c start earlier).epoch + 1 ∧ rs = scan c (run c start earlier).fs k paths

theorem Displayed.extend {c start xs t rs} (h : Displayed c start xs t rs) (a : Cmd) :
    Displayed c start (a :: xs) t rs := by
  obtain ⟨l,e,n,m,ps,rfl,rest⟩ := h
  exact ⟨a :: l,e,n,m,ps,rfl,rest⟩

-- The row was in a preview, and that preview's ticket was confirmed while live.
def Approved (c : Catalog) (start : State) (xs : List Cmd) (r : Row) : Prop :=
  ∃ later earlier t rows,
    xs = later ++ .confirm t :: earlier ∧
    (run c start earlier).epoch = t ∧ (run c start earlier).shown = some rows ∧
    Displayed c start earlier t rows ∧ r ∈ rows

theorem Approved.extend {c start xs r} (h : Approved c start xs r) (a : Cmd) :
    Approved c start (a :: xs) r := by
  obtain ⟨l,e,t,rs,rfl,rest⟩ := h
  exact ⟨a :: l,e,t,rs,rfl,rest⟩

theorem clean_pops {c : Catalog} {s : State} {r : Row} {rest : List Row} (x : Context)
    (h : s.todo = r :: rest) : (step c s (.clean x)).todo = rest := by simp [step,h]

theorem erased_skip {c : Catalog} {fs : FS} {x : Context} {r : Row} {b : Bool} :
    attempt c (erase fs r.path.slot) x r b = false := missing_skip (by simp [erase])

structure Valid (c : Catalog) (start : State) (xs : List Cmd) (s : State) : Prop where
  displayed : ∀ rs, s.shown = some rs → Displayed c start xs s.epoch rs
  queued : ∀ r, r ∈ s.todo → Approved c start xs r

theorem invariant (c : Catalog) (fs : FS) (n : Nat) (xs : List Cmd) :
    Valid c (idle fs n) xs (run c (idle fs n) xs) := by
  induction xs with
  | nil => exact ⟨by simp [run,idle], by simp [run,idle]⟩
  | cons a xs ih =>
    let s := run c (idle fs n) xs
    change Valid _ _ _ (step c s a)
    cases a with
    | showRows start stop paths =>
      refine ⟨?_,by simp [step]⟩
      intro rs eq
      simp only [step, Option.ite_none_right_eq_some, Option.some.injEq] at eq
      obtain ⟨ok,rfl⟩ := eq
      simp only [steady, Bool.and_eq_true, decide_eq_true_eq] at ok
      exact ⟨[],xs,start,stop,paths,rfl,⟨ok.1.1.1,ok.1.1.2,ok.1.2,ok.2⟩,rfl,rfl⟩
    | reset => exact ⟨by simp [step,idle],by simp [step,idle]⟩
    | env other => exact ⟨fun rs eq => (ih.displayed rs eq).extend _,fun r h => (ih.queued r h).extend _⟩
    | confirm t =>
      refine ⟨by simp [step],?_⟩
      intro r h
      change r ∈ (if t = s.epoch then s.shown.getD [] else []) at h
      split at h
      · next eq =>
          cases hp : s.shown with
          | none => simp [hp] at h
          | some rs =>
            have hscan := ih.displayed rs hp
            exact ⟨[],xs,t,rs,rfl,eq.symm,hp,eq.symm ▸ hscan,by simpa [hp] using h⟩
      · contradiction
    | clean x =>
      simp only [step]
      split
      · exact ⟨fun rs eq => (ih.displayed rs eq).extend _,fun r h => (ih.queued r h).extend _⟩
      next row rest h =>
        refine ⟨fun rs eq => (ih.displayed rs eq).extend _,fun r hr => (ih.queued r ?_).extend _⟩
        change r ∈ s.todo
        rw [h]
        exact List.mem_cons_of_mem _ hr

-- A slot changed by any clean step held exactly an approved, safe object.
theorem delete_safe (c : Catalog) (fs : FS) (n : Nat) (xs : List Cmd)
    (x : Context) (slot : Nat) (s : State) (hs : s = run c (idle fs n) xs)
    (changed : (step c s (.clean x)).fs slot ≠ s.fs slot) :
    ∃ r o, Approved c (idle fs n) xs r ∧ r.path.slot = slot ∧ Safe c s.fs x r o ∧
      (step c s (.clean x)).fs = erase s.fs slot := by
  have inv := invariant c fs n xs
  rw [← hs] at inv
  cases q : s.todo with
  | nil => simp [step,q] at changed
  | cons r rest =>
    cases ok : attempt c s.fs x r true with
    | false => simp [step,q,ok] at changed
    | true =>
      have eq : r.path.slot = slot := by
        apply Classical.byContradiction; intro neq
        simp [step,q,ok,erase,Ne.symm neq] at changed
      obtain ⟨_,o,safe⟩ := attempt_safe ok
      exact ⟨r,o,inv.queued r (by simp [q]),eq,safe,by simp [step,q,ok,eq]⟩

-- An approved row was scanned from the disk as it was then. For Temp, so was its group.
theorem original_object {c : Catalog} {start : State} {xs : List Cmd} {r : Row}
    (h : Approved c start xs r) :
    ∃ later earlier k e ps, xs = later ++ .showRows k e ps :: earlier ∧ InStep k e ∧
      (run c start earlier).fs r.path.slot = some r.saved ∧ r.scanned = k ∧
      Listed c (run c start earlier).fs k r := by
  obtain ⟨l,e,t,rs,rfl,_,_,⟨l',e',k,m,ps,rfl,ok,_,rfl⟩,mem⟩ := h
  have origin := scan_origin mem
  exact ⟨l ++ .confirm t :: l',e',k,m,ps,by simp,ok,origin⟩

def Unconfirmed (xs : List Cmd) : Prop := ∀ t, Cmd.confirm t ∉ xs

theorem no_confirmation (c : Catalog) (fs : FS) (n : Nat) (xs : List Cmd)
    (h : Unconfirmed xs) (x : Context) :
    step c (run c (idle fs n) xs) (.clean x) = run c (idle fs n) xs := by
  have empty : (run c (idle fs n) xs).todo = [] := by
    cases q : (run c (idle fs n) xs).todo with
    | nil => rfl
    | cons r rest =>
      obtain ⟨l,e,t,_,eq,_⟩ := (invariant c fs n xs).queued r (by simp [q])
      exact (h t (by rw [eq]; simp)).elim
  simp [step,empty]

theorem epoch_mono (c : Catalog) (s : State) (xs : List Cmd) :
    s.epoch ≤ (run c s xs).epoch := by
  induction xs with
  | nil => exact Nat.le_refl _
  | cons a xs ih =>
    apply Nat.le_trans ih
    cases a <;> simp [run,step,idle]
    split <;> simp

theorem ticket_once (c : Catalog) (s : State) (xs : List Cmd) :
    let later := run c (step c s (.confirm s.epoch)) xs
    later.epoch ≠ s.epoch ∧ (step c later (.confirm s.epoch)).todo = [] := by
  have h := epoch_mono c (step c s (.confirm s.epoch)) xs
  change s.epoch + 1 ≤ _ at h
  exact ⟨Nat.ne_of_gt h, ite_eq_right (Nat.ne_of_lt h)⟩

theorem reset_safe (c : Catalog) (s : State) (xs : List Cmd) (x : Context) :
    let fresh := step c s .reset
    let later := run c fresh xs
    (step c later (.confirm s.epoch)).todo = [] ∧
    (Unconfirmed xs → step c later (.clean x) = later) ∧
    (∀ r, r ∈ later.todo → Approved c fresh xs r) := by
  have h := epoch_mono c (step c s .reset) xs
  change s.epoch + 1 ≤ _ at h
  exact ⟨ite_eq_right (Nat.ne_of_lt h),fun no => no_confirmation _ _ _ _ no _,
    (invariant c s.fs (s.epoch + 1) xs).queued⟩

theorem frame (c : Catalog) (s : State) (a : Cmd)
    (host : ∀ fs, a ≠ .env fs) (engine : ∀ x, a ≠ .clean x) :
    (step c s a).fs = s.fs := by
  cases a <;> simp_all [step,idle]

-- An empty queue stays empty until something is confirmed.
theorem idle_queue (c : Catalog) (s : State) (empty : s.todo = []) (xs : List Cmd)
    (no : Unconfirmed xs) : (run c s xs).todo = [] := by
  induction xs with
  | nil => exact empty
  | cons a xs ih =>
    have tail : Unconfirmed xs := fun t mem => no t (List.mem_cons_of_mem a mem)
    cases a with
    | confirm t => exact (no t (by simp)).elim
    | env => exact ih tail
    | showRows => simp [run,step]
    | reset => simp [run,step,idle]
    | clean => simp [run,step,ih tail]

-- A new scan voids earlier consent: until a confirmation, cleaning does nothing.
theorem rescan_voids (c : Catalog) (s : State) (k e : Clock) (ps : List Path) (xs : List Cmd)
    (x : Context) (no : Unconfirmed xs) :
    let later := run c (step c s (.showRows k e ps)) xs
    step c later (.clean x) = later := by
  have empty := idle_queue c (step c s (.showRows k e ps)) (by simp [step]) xs no
  simp only [step] at empty ⊢
  simp [empty]

-- What the disk would be if only other programs had acted.
def environmentOnly (fs : FS) : List Cmd → FS
  | [] => fs
  | .env other :: _ => other
  | _ :: xs => environmentOnly fs xs

theorem unconfirmed_history (c : Catalog) (fs : FS) (n : Nat) (xs : List Cmd)
    (h : Unconfirmed xs) : (run c (idle fs n) xs).fs = environmentOnly fs xs := by
  induction xs with
  | nil => rfl
  | cons a xs ih =>
    have tail : Unconfirmed xs := fun t mem => h t (List.mem_cons_of_mem a mem)
    cases a with
    | confirm t => exact (h t (by simp)).elim
    | env => rfl
    | clean x =>
      rw [run, no_confirmation c fs n xs tail x]
      exact ih tail
    | showRows | reset => exact ih tail
