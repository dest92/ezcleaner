import Model

-- Concrete cases that Lean decides. Each refusal differs from the accepted
-- deletion below in one field. A weakened guard makes one of these false.
namespace Witness

def info : Meta := ⟨10,.file,1,false,42,1,1,1,0⟩
def leaf : Obj := ⟨20,info,some true,false⟩
def root : Obj := ⟨10,{info with form := .dir, parent := 0},some true,false⟩
def sub : Obj := ⟨11,{info with form := .dir, parent := 10},some true,false⟩
def inner : Obj := {leaf with info := {info with parent := 11}}

def catalog (kind : Kind) : Catalog := fun id => if id = 10 then some kind else none
def disk (r d o : Obj) : FS
  | 1 => some r
  | 2 => some o
  | 3 => some d
  | _ => none

def now : Clock := ⟨604901000,5000⟩
def user : Context := ⟨now,false,false,false⟩
def direct : List Hop := [⟨1,10⟩]
def nested : List Hop := [⟨3,11⟩,⟨1,10⟩]
def row (kind : Kind) (parents : List Hop) (o : Obj) : Row := ⟨⟨2,parents,kind,[]⟩,o,now⟩

-- The row was saved from this very object, so only the state itself can refuse it.
def target (kind : Kind) (o : Obj) (x : Context := user) : Bool :=
  attempt (catalog kind) (disk root sub o) x (row kind direct o) true
def above (r d : Obj) : Bool :=
  attempt (catalog .temp) (disk r d inner) user (row .temp nested inner) true
def with_ (m : Meta) : Obj := {leaf with info := m}
def dir_ (m : Meta) : Obj := {sub with info := m}

theorem accepted : target .temp leaf ∧ target .cache leaf ∧ above root sub ∧
    target .temp (with_ {info with form := .emptyDir}) := by decide

theorem future_time : ¬ target .cache (with_ {info with created := 604902}) ∧
    ¬ target .cache (with_ {info with written := 604902}) ∧
    ¬ target .cache (with_ {info with changed := 604902}) := by decide
theorem missing_time : ¬ target .cache (with_ {info with created := 0}) ∧
    ¬ target .cache (with_ {info with written := 0}) ∧
    ¬ target .cache (with_ {info with changed := 0}) := by decide
theorem recent_temp : ¬ target .temp (with_ {info with created := 102}) ∧
    ¬ target .temp (with_ {info with written := 102}) ∧
    ¬ target .temp (with_ {info with changed := 102}) ∧
    target .cache (with_ {info with changed := 102}) := by decide

theorem guarded_target : ¬ target .temp (with_ {info with guarded := true}) := by decide
theorem busy_target : ¬ target .temp {leaf with busy := true} := by decide
theorem link_target : ¬ target .temp (with_ {info with form := .reparse}) := by decide
theorem full_folder : ¬ target .temp (with_ {info with form := .dir}) := by decide
theorem hard_link : ¬ target .temp (with_ {info with links := 2}) := by decide
theorem unknown_target : ¬ target .temp {leaf with evidence := none} ∧
    ¬ target .temp {leaf with evidence := some false} := by decide
theorem root_target : ¬ attempt (fun id => if id = 10 ∨ id = 20 then some .temp else none)
    (disk root sub leaf) user (row .temp direct leaf) true := by decide

theorem guarded_ancestor : ¬ above root (dir_ {sub.info with guarded := true}) := by decide
theorem busy_ancestor : ¬ above root {sub with busy := true} := by decide
theorem link_ancestor : ¬ above root (dir_ {sub.info with form := .reparse}) := by decide
theorem linked_ancestor : ¬ above root (dir_ {sub.info with links := 2}) := by decide
theorem unknown_ancestor : ¬ above root {sub with evidence := none} := by decide
theorem swapped_ancestor : ¬ above root {sub with id := 12} := by decide
theorem moved_ancestor : ¬ above root (dir_ {sub.info with parent := 99}) := by decide
theorem bad_root : ¬ above {root with info := {root.info with form := .reparse}} sub := by decide
theorem no_root : ¬ attempt (fun _ => none) (disk root sub leaf) user (row .temp direct leaf) true ∧
    ¬ attempt (catalog .cache) (disk root sub leaf) user (row .temp direct leaf) true := by decide
theorem moved_target : ¬ target .temp (with_ {info with parent := 99}) := by decide

def after (o : Obj) : Bool :=
  attempt (catalog .temp) (disk root sub o) user (row .temp direct leaf) true
theorem replaced : ¬ after {leaf with id := 21} ∧ ¬ after (with_ {info with size := 43}) := by decide

def at_ (utc ticks : Nat) : Bool := target .temp leaf ⟨⟨utc,ticks⟩,false,false,false⟩
theorem clock_jump : at_ 604902000 5000 ∧ at_ 604902000 7000 ∧ ¬ at_ 604902001 5000 ∧
    ¬ at_ 604902000 7001 ∧ ¬ at_ 604900999 5000 ∧ ¬ at_ 604901000 4999 := by decide
theorem last_second : target .temp (with_ {info with changed := 101}) := by decide
theorem elevated_run : ¬ target .temp leaf ⟨now,false,true,false⟩ ∧
    ¬ target .temp leaf ⟨now,true,false,false⟩ := by decide

-- Slot 2 is an old file. Slot 3 is in the same Temp group.
def shown (kind : Kind) (other : Obj) : Nat :=
  (scan (catalog kind) (disk root other leaf) now [⟨2,direct,kind,[2,3]⟩]).length
theorem group : shown .temp sub = 1 ∧ shown .temp (dir_ {sub.info with changed := 102}) = 0 ∧
    shown .temp {sub with evidence := none} = 0 ∧
    shown .temp (dir_ {sub.info with form := .reparse}) = 0 ∧
    shown .temp (dir_ {sub.info with links := 2}) = 0 ∧
    shown .temp (dir_ {sub.info with guarded := true}) = 0 ∧
    shown .cache (dir_ {sub.info with changed := 102}) = 1 := by decide

theorem missing_member :
    (scan (catalog .temp) (disk root sub leaf) now [⟨2,direct,.temp,[2,9]⟩]).length = 0 := by decide

-- A preview of one object, with no group to hide behind.
def listed (kind : Kind) (o : Obj) : Nat :=
  (scan (catalog kind) (disk root sub o) now [⟨2,direct,kind,[]⟩]).length
theorem preview_checks : listed .cache leaf = 1 ∧
    listed .cache (with_ {info with guarded := true}) = 0 ∧
    listed .cache (with_ {info with form := .reparse}) = 0 ∧
    listed .cache (with_ {info with links := 2}) = 0 ∧
    listed .cache {leaf with evidence := none} = 0 := by decide
theorem preview_age : listed .cache (with_ {info with changed := 604902}) = 0 ∧
    listed .temp (with_ {info with changed := 102}) = 0 ∧
    listed .cache (with_ {info with changed := 102}) = 1 := by decide

-- Recent when the scan started stays recent, however late the cleaning runs.
theorem scan_age : ¬ target .temp (with_ {info with changed := 102})
    ⟨⟨604902000,6000⟩,false,false,false⟩ := by decide

def path : Path := ⟨2,direct,.temp,[2]⟩
def after_ (xs : List Cmd) : State := run (catalog .temp) (idle (disk root sub leaf) 0) xs
def show_ := Cmd.showRows now now [path]
theorem deletes : (after_ [.clean user,.confirm 1,show_]).fs 2 = none ∧
    (after_ [.clean user,.confirm 1,show_]).fs 1 = some root := by decide
theorem no_consent : (after_ [.clean user,show_]).fs 2 = some leaf ∧
    ¬ attempt (catalog .temp) (disk root sub leaf) user (row .temp direct leaf) false := by decide
theorem wrong_ticket : (after_ [.confirm 0,show_]).todo.length = 0 := by decide
theorem old_ticket : (after_ [.confirm 1,.reset,show_]).todo.length = 0 ∧
    1 < (after_ [.reset,show_]).epoch := by decide
theorem pops : (after_ [.confirm 1,show_]).todo.length = 1 ∧
    (after_ [.clean user,.confirm 1,show_]).todo.length = 0 ∧
    (after_ [.clean user,.env (fun _ => none),.confirm 1,show_]).todo.length = 0 := by decide

theorem rescan : (after_ [show_,.confirm 1,show_]).todo.length = 0 := by decide
theorem used_preview : (after_ [.confirm 2,.confirm 1,show_]).todo.length = 0 := by decide
theorem bad_ticket : (after_ [.confirm 99,.confirm 1,show_]).todo.length = 0 := by decide
theorem scan_clock :
    (after_ [.confirm 1,.showRows now ⟨604903001,5000⟩ [path]]).todo.length = 0 := by decide

def v (n : Nat) : Image := some ⟨n,[1]⟩
theorem undoing : undo ⟨v 1,v 2⟩ (v 2) true true = .restore (v 1) ∧
    undo ⟨none,v 2⟩ (v 2) true true = .restore none ∧
    undo ⟨v 1,v 2⟩ (v 3) true true = .refuse ∧ undo ⟨v 1,v 2⟩ (v 2) false true = .refuse ∧
    undo ⟨v 1,v 2⟩ (v 2) true false = .refuse := by decide
theorem applying : applyChange (v 1) (v 1) (v 2) true = some (⟨v 1,v 2⟩,v 2) ∧
    applyChange (v 3) (v 1) (v 2) true = none ∧ applyChange (v 1) (v 1) (v 2) false = none := by decide

-- Not used by v1, but part of the shared decision function.
theorem isolation : ¬ allow ⟨.adminTemp,.week,true,true,true,true,true,false⟩ ∧
    allow ⟨.adminTemp,.week,true,true,true,true,true,true⟩ := by decide
theorem handler : allow ⟨.managed,.unused,true,true,true,true,true,false⟩ := by decide

end Witness
