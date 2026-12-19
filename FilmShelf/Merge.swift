import Foundation

extension Library.Personal {
    // Compare both shelves with the last successful exchange. Preserve both versions
    // when two devices edit the same recipe independently.
    static func merge(local:Self,remote:Self,base:Self) throws -> Self {
        func indexed(_ recipes:[Recipe]) throws -> [String:Recipe] {
            var index=[String:Recipe]()
            for recipe in recipes {
                guard UUID(uuidString:recipe.id) != nil, index[recipe.id]==nil else {
                    throw TransferError("Invalid or duplicate personal recipe ID. Sync stopped.")
                }
                index[recipe.id]=recipe
            }
            return index
        }
        let left=try indexed(local.recipes),right=try indexed(remote.recipes),old=try indexed(base.recipes)
        if local==base || local==remote {return remote}
        if remote==base {return local}
        var merged=Self()
        var visited=Set<String>()
        for entry in local.recipes+remote.recipes where visited.insert(entry.id).inserted {
            let id=entry.id
            let a=left[id],b=right[id]
            if a==b || b==old[id] {
                if let a {merged.recipes.append(a)}
            } else if a==old[id] {
                if let b {merged.recipes.append(b)}
            } else {
                if let a {merged.recipes.append(a)}
                if var b {
                    if a != nil {b.id=UUID().uuidString;b.name+=" (conflict copy)"}
                    merged.recipes.append(b)
                }
            }
        }
        func combine(_ a:Set<String>,_ b:Set<String>,_ before:Set<String>)->Set<String> {
            a.intersection(b).union(a.union(b).subtracting(before))
        }
        merged.stars=combine(local.stars,remote.stars,base.stars)
        for name in Set(local.collections.keys).union(remote.collections.keys) {
            let a=local.collections[name],b=remote.collections[name],before=base.collections[name]
            if a==before {merged.collections[name]=b}
            else if b==before {merged.collections[name]=a}
            else {merged.collections[name]=combine(a ?? [],b ?? [],before ?? [])}
        }
        let deleted=Set(old.keys).subtracting(merged.recipes.map(\.id))
        for id in deleted {merged.delete(id)}
        return merged
    }
}
