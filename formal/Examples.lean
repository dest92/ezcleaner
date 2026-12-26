import Session

namespace Fixture

def catalog : Catalog := fun id => if id = 10 then some .temp else none

def leaf : Obj := ⟨20, ⟨10,.file,1,false,false,42,0,0,0,0⟩, some true⟩
def root : Obj := ⟨10, { leaf.info with form := .dir, parent := 0 }, some true⟩
def disk (o : Obj) : FS
  | 1 => some root
  | 2 => some o
  | _ => none

def path : Path := ⟨2,[⟨1,10⟩],.temp⟩
def ctx : Context := ⟨604800,false,false,false⟩
def showOne := Cmd.showRows ctx.now [path]
def preview := run catalog (idle (disk leaf) 0) [showOne]
def complete := run catalog (idle (disk leaf) 0) [.clean ctx,.confirm 1,showOne]

def swap : Obj := { leaf with id := 21 }
def linked : Obj := { leaf with info := {leaf.info with links := 2} }

def ignoreId (r : Row) (o : Obj) : Bool :=
  let f := facts catalog (disk o) ctx r o true
  allow {f with unchanged := decide (o.info = r.saved.info ∧ o.evidence = r.saved.evidence)}

-- Omit the count at both scan and disposition, keeping the real count in the snapshot.
def ignoreLinks (o : Obj) : Bool :=
  let r := Row.mk path o ctx.now
  let pass := decide (Clear catalog r o) && chain catalog (disk o) path.kind o.info.parent path.parents
  let f := facts catalog (disk o) ctx r o true
  (pass && eligible path.kind f.age) && allow {f with checked := pass && decide (r.scannedAt ≤ ctx.now)}

def ignoreConfirmation (f : Facts) : Bool := allow {f with confirmed := true}

end Fixture

open Fixture

theorem permitted_deletion :
    preview.fs 2 = some leaf ∧ complete.fs 2 = none ∧ complete.fs 1 = some root := by decide

theorem identity_mutant :
    preview.shown = some [⟨path,leaf,ctx.now⟩] ∧ swap.id ≠ leaf.id ∧
    ignoreId ⟨path,leaf,ctx.now⟩ swap ∧ ¬ attempt catalog (disk swap) ctx ⟨path,leaf,ctx.now⟩ true := by
  refine ⟨rfl,?_⟩
  decide

theorem link_mutant :
    linked.info.links = 2 ∧ ignoreLinks linked ∧
    scan catalog (disk linked) ctx.now [path] = [] ∧
    ¬ attempt catalog (disk linked) ctx ⟨path,linked,ctx.now⟩ true := by
  exact ⟨rfl,rfl,rfl,by decide⟩

theorem confirmation_mutant :
    preview.todo = [] ∧ ignoreConfirmation (facts catalog preview.fs ctx ⟨path,leaf,ctx.now⟩ leaf false) ∧
    ¬ attempt catalog preview.fs ctx ⟨path,leaf,ctx.now⟩ false ∧
    (step catalog preview (.clean ctx)).fs 2 = some leaf := by
  exact ⟨rfl,by decide⟩
