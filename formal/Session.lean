import Engine

structure State where
  fs : FS
  epoch : Nat
  shown : Option (List Row)
  todo : List Row

inductive Cmd where
  | showRows (now : Nat) (paths : List Path)
  | confirm (ticket : Nat)
  | clean (ctx : Context)
  | env (replacement : FS)
  | reset  -- crash/restart, cancellation, expiry or invalidation

def idle (fs : FS) (epoch : Nat) : State := ⟨fs, epoch, none, []⟩

def erase (fs : FS) (slot : Nat) : FS := fun x => if x = slot then none else fs x

def step (c : Catalog) (s : State) : Cmd → State
  | .showRows now paths => ⟨s.fs, s.epoch + 1, some (scan c s.fs now paths), []⟩
  | .confirm n =>
    let rows := if n = s.epoch then s.shown.getD [] else []
    ⟨s.fs, s.epoch + 1, none, rows⟩
  | .env fs => { s with fs }
  | .reset => idle s.fs (s.epoch + 1)
  | .clean ctx =>
    match s.todo with
    | [] => s
    | r :: rest =>
      let fs := if attempt c s.fs ctx r true then erase s.fs r.path.slot else s.fs
      { s with fs, todo := rest }

-- Most recent command first. No bound on history, file systems or ticket numbers.
def run (c : Catalog) (start : State) : List Cmd → State
  | [] => start
  | cmd :: xs => step c (run c start xs) cmd

def Displayed (c : Catalog) (start : State) (xs : List Cmd) (t : Nat) (rs : List Row) : Prop :=
  ∃ later earlier now paths, xs = later ++ .showRows now paths :: earlier ∧
    t = (run c start earlier).epoch + 1 ∧ rs = scan c (run c start earlier).fs now paths

theorem Displayed.extend {c start xs t rs} (h : Displayed c start xs t rs) (a : Cmd) :
    Displayed c start (a :: xs) t rs := by
  obtain ⟨l,e,n,ps,rfl,rest⟩ := h
  exact ⟨a :: l,e,n,ps,rfl,rest⟩

def Approved (c : Catalog) (start : State) (xs : List Cmd) (r : Row) : Prop :=
  ∃ later earlier t rows,
    xs = later ++ .confirm t :: earlier ∧
    (run c start earlier).epoch = t ∧ (run c start earlier).shown = some rows ∧
    Displayed c start earlier t rows ∧ r ∈ rows

theorem Approved.extend {c start xs r} (h : Approved c start xs r) (a : Cmd) :
    Approved c start (a :: xs) r := by
  obtain ⟨l,e,t,rs,rfl,rest⟩ := h
  exact ⟨a :: l,e,t,rs,rfl,rest⟩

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
    | showRows now paths =>
      refine ⟨?_,by simp [step]⟩
      intro rs eq
      exact ⟨[],xs,now,paths,rfl,rfl,(Option.some.inj eq).symm⟩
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
    | clean ctx =>
      simp only [step]
      split
      · exact ⟨fun rs eq => (ih.displayed rs eq).extend _,fun r h => (ih.queued r h).extend _⟩
      next row rest h =>
        refine ⟨fun rs eq => (ih.displayed rs eq).extend _,fun r hr => (ih.queued r ?_).extend _⟩
        change r ∈ s.todo
        rw [h]
        exact List.mem_cons_of_mem _ hr

-- A changed slot on any engine step is exactly the confirmed object.
theorem delete_safe (c : Catalog) (fs : FS) (n : Nat) (xs : List Cmd)
    (ctx : Context) (slot : Nat) (s : State) (hs : s = run c (idle fs n) xs)
    (changed : (step c s (.clean ctx)).fs slot ≠ s.fs slot) :
    ∃ r, Approved c (idle fs n) xs r ∧ r.path.slot = slot ∧ Safe c s.fs ctx r ∧
      (step c s (.clean ctx)).fs = erase s.fs slot := by
  have inv := invariant c fs n xs
  rw [← hs] at inv
  cases q : s.todo with
  | nil => simp [step,q] at changed
  | cons r rest =>
    cases ok : attempt c s.fs ctx r true with
    | false => simp [step,q,ok] at changed
    | true =>
      have eq : r.path.slot = slot := by
        apply Classical.byContradiction; intro neq
        simp [step,q,ok,erase,Ne.symm neq] at changed
      exact ⟨r,inv.queued r (by simp [q]),eq,(attempt_safe ok).2,by simp [step,q,ok,eq]⟩

def Unconfirmed (xs : List Cmd) : Prop := ∀ t, Cmd.confirm t ∉ xs

theorem no_confirmation (c : Catalog) (fs : FS) (n : Nat) (xs : List Cmd)
    (h : Unconfirmed xs) (ctx : Context) :
    step c (run c (idle fs n) xs) (.clean ctx) = run c (idle fs n) xs := by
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

-- Even a replay after an arbitrary number of rescans/restarts cannot load work.
theorem ticket_once (c : Catalog) (s : State) (xs : List Cmd) :
    let later := run c (step c s (.confirm s.epoch)) xs
    later.epoch ≠ s.epoch ∧ (step c later (.confirm s.epoch)).todo = [] := by
  have h := epoch_mono c (step c s (.confirm s.epoch)) xs
  change s.epoch + 1 ≤ _ at h
  exact ⟨Nat.ne_of_gt h, ite_eq_right (Nat.ne_of_lt h)⟩

theorem restart_safe (c : Catalog) (s : State) (xs : List Cmd) (ctx : Context) :
    let fresh := step c s .reset
    let later := run c fresh xs
    (step c later (.confirm s.epoch)).todo = [] ∧
    (Unconfirmed xs → step c later (.clean ctx) = later) ∧
    (∀ r, r ∈ later.todo → Approved c fresh xs r) := by
  have h := epoch_mono c (step c s .reset) xs
  change s.epoch + 1 ≤ _ at h
  exact ⟨ite_eq_right (Nat.ne_of_lt h),fun no => no_confirmation _ _ _ _ no _,
    (invariant c s.fs (s.epoch + 1) xs).queued⟩

theorem original_object {c : Catalog} {start : State} {xs : List Cmd} {r : Row}
    (h : Approved c start xs r) :
    ∃ later earlier now ps, xs = later ++ .showRows now ps :: earlier ∧
      (run c start earlier).fs r.path.slot = some r.saved ∧
      checked c (run c start earlier).fs r r.saved ∧ r.scannedAt = now := by
  obtain ⟨l,e,t,rs,rfl,_,_,⟨l',e',now,ps,rfl,_,rfl⟩,mem⟩ := h
  have origin := scan_origin mem
  exact ⟨l ++ .confirm t :: l',e',now,ps,by simp,origin.1,origin.2.1,origin.2.2.1⟩

theorem frame (c : Catalog) (s : State) (a : Cmd)
    (host : ∀ fs, a ≠ .env fs) (engine : ∀ ctx, a ≠ .clean ctx) :
    (step c s a).fs = s.fs := by
  cases a <;> simp_all [step,idle]

-- Project away all cleaner commands, retaining just the last environment update.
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
    | clean ctx =>
      rw [run, no_confirmation c fs n xs tail ctx]
      exact ih tail
    | showRows | reset => exact ih tail
