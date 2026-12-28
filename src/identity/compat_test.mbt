///|
fn replace_identity(
  m : @identity.IdentityManifest,
  index : Int32,
  entry : @identity.IdentityEntry,
) -> @identity.IdentityManifest {
  let ids : Array[@identity.IdentityEntry] = []
  for i in 0..<m.identities.length() {
    if i == index {
      ids.push(entry)
    } else {
      ids.push(m.identities[i])
    }
  }
  { ..m, identities: ids, manifest_sha256: m.manifest_sha256, }
}

///|
fn drop_identity(
  m : @identity.IdentityManifest,
  index : Int32,
) -> @identity.IdentityManifest {
  let ids : Array[@identity.IdentityEntry] = []
  for i in 0..<m.identities.length() {
    if i != index {
      ids.push(m.identities[i])
    }
  }
  { ..m, identities: ids, }
}

///|
fn change_codes(entry : @identity.IdentityCompatEntry) -> Array[String] {
  entry.changes
}

///|
test "identical manifests are compatible with no changes" {
  let m = @identity.identity_manifest()
  let report = @identity.identity_compat_report(m, m)
  assert_eq(report.status, "compatible")
  assert_eq(report.unchanged_entries, 15)
  assert_eq(report.added_entries, 0)
  assert_eq(report.incompatible_entries, 0)
  for entry in report.entries {
    assert_eq(change_codes(entry).length(), 0)
  }
}

///|
test "digest change is incompatible" {
  let m = @identity.identity_manifest()
  let changed = replace_identity(m, 0, {
    ..m.identities[0],
    sha256: "0000000000000000000000000000000000000000000000000000000000000000",
  })
  let report = @identity.identity_compat_report(m, changed)
  assert_eq(report.status, "incompatible")
  assert_eq(report.incompatible_entries, 1)
  let entry = report.entries[0]
  assert_eq(entry.kind, "cost_model")
  assert_true(entry.changes.contains("digest-changed"))
}

///|
test "status and id changes are incompatible" {
  let m = @identity.identity_manifest()
  let status_changed = replace_identity(m, 0, {
    ..m.identities[0],
    status: "evaluating",
  })
  let status_report = @identity.identity_compat_report(m, status_changed)
  assert_eq(status_report.status, "incompatible")
  assert_true(status_report.entries[0].changes.contains("status-changed"))
  let id_changed = replace_identity(m, 0, { ..m.identities[0], id: "cost-v2", })
  let id_report = @identity.identity_compat_report(m, id_changed)
  assert_eq(id_report.status, "incompatible")
  assert_true(id_report.entries[0].changes.contains("id-changed"))
}

///|
test "added identity is compatible, removed identity is not" {
  let m = @identity.identity_manifest()
  let older = drop_identity(m, m.identities.length() - 1)
  let forward = @identity.identity_compat_report(older, m)
  assert_eq(forward.status, "compatible")
  assert_eq(forward.added_entries, 1)
  let backward = @identity.identity_compat_report(m, older)
  assert_eq(backward.status, "incompatible")
  assert_eq(backward.incompatible_entries, 1)
  assert_true(
    backward.entries[backward.entries.length() - 1].changes.contains("removed"),
  )
}

///|
test "reference JSON roundtrips through the canonical digest" {
  let m = @identity.identity_manifest()
  let report = @identity.check_identity_manifest(m.to_json()) catch {
    @identity.IdentityCompatMalformed(msg) => abort("malformed: " + msg)
    @identity.IdentityCompatUnsupported(msg) => abort("unsupported: " + msg)
    @identity.IdentityCompatResourceLimit(msg) => abort("limit: " + msg)
  }
  assert_eq(report.reference_manifest_sha256, m.manifest_sha256)
  assert_eq(report.current_manifest_sha256, m.manifest_sha256)
  assert_eq(report.status, "compatible")
  assert_eq(report.unchanged_entries, 15)
}

///|
test "reference with a stale digest is rejected" {
  let m = @identity.identity_manifest()
  let zeros = "0000000000000000000000000000000000000000000000000000000000000000"
  let text = m.to_json().replace(old=m.manifest_sha256, new=zeros)
  let rejected = try {
    let _ = @identity.check_identity_manifest(text)
    false
  } catch {
    @identity.IdentityCompatMalformed(_) => true
    _ => false
  }
  assert_true(rejected)
}

///|
test "compatibility JSON carries counts and nullable sides" {
  let m = @identity.identity_manifest()
  let older = drop_identity(m, m.identities.length() - 1)
  let report = @identity.identity_compat_report(older, m)
  let json = report.to_json()
  assert_true(json.contains("\"schema_version\": \"identity-compat-v1\""))
  assert_true(json.contains("\"added_entries\": 1"))
  assert_true(json.contains("\"reference_id\": null"))
  assert_true(json.has_suffix("}\n"))
}

///|
fn drop_format(
  m : @identity.IdentityManifest,
  index : Int32,
) -> @identity.IdentityManifest {
  let out : Array[@identity.FormatEntry] = []
  for i in 0..<m.formats.length() {
    if i != index {
      out.push(m.formats[i])
    }
  }
  { ..m, formats: out, }
}

///|
fn replace_format(
  m : @identity.IdentityManifest,
  index : Int32,
  entry : @identity.FormatEntry,
) -> @identity.IdentityManifest {
  let out : Array[@identity.FormatEntry] = []
  for i in 0..<m.formats.length() {
    if i == index {
      out.push(entry)
    } else {
      out.push(m.formats[i])
    }
  }
  { ..m, formats: out, }
}

///|
fn drop_adapter(
  m : @identity.IdentityManifest,
  index : Int32,
) -> @identity.IdentityManifest {
  let out : Array[@identity.AdapterEntry] = []
  for i in 0..<m.adapters.length() {
    if i != index {
      out.push(m.adapters[i])
    }
  }
  { ..m, adapters: out, }
}

///|
fn replace_adapter(
  m : @identity.IdentityManifest,
  index : Int32,
  entry : @identity.AdapterEntry,
) -> @identity.IdentityManifest {
  let out : Array[@identity.AdapterEntry] = []
  for i in 0..<m.adapters.length() {
    if i == index {
      out.push(entry)
    } else {
      out.push(m.adapters[i])
    }
  }
  { ..m, adapters: out, }
}

///|
test "format removal is incompatible, format addition is allowed" {
  let m = @identity.identity_manifest()
  let older = drop_format(m, m.formats.length() - 1)
  let forward = @identity.identity_compat_report(older, m)
  assert_eq(forward.status, "compatible")
  assert_eq(forward.incompatible_formats, 0)
  assert_true(
    forward.formats[forward.formats.length() - 1].changes.contains("added"),
  )
  let backward = @identity.identity_compat_report(m, older)
  assert_eq(backward.status, "incompatible")
  assert_eq(backward.incompatible_formats, 1)
  assert_true(
    backward.formats[backward.formats.length() - 1].changes.contains("removed"),
  )
}

///|
test "format purpose text does not change compatibility" {
  let m = @identity.identity_manifest()
  let renamed = replace_format(m, 0, {
    ..m.formats[0],
    purpose: "legacy description",
  })
  let report = @identity.identity_compat_report(m, renamed)
  assert_eq(report.status, "compatible")
  for entry in report.formats {
    assert_eq(entry.changes.length(), 0)
  }
}

///|
test "adapter capability change is incompatible and names the field" {
  let m = @identity.identity_manifest()
  let flipped = replace_adapter(m, 0, { ..m.adapters[0], memory_limit: true, })
  let report = @identity.identity_compat_report(m, flipped)
  assert_eq(report.status, "incompatible")
  assert_eq(report.incompatible_adapters, 1)
  assert_true(report.adapters[0].changes.contains("capability-changed"))
  assert_eq(report.adapters[0].changed_capabilities, [
    "memory_limit=false->true",
  ])
}

///|
test "adapter removal is incompatible, adapter addition is allowed" {
  let m = @identity.identity_manifest()
  let older = drop_adapter(m, m.adapters.length() - 1)
  let forward = @identity.identity_compat_report(older, m)
  assert_eq(forward.status, "compatible")
  assert_eq(forward.incompatible_adapters, 0)
  assert_true(
    forward.adapters[forward.adapters.length() - 1].changes.contains("added"),
  )
  let backward = @identity.identity_compat_report(m, older)
  assert_eq(backward.status, "incompatible")
  assert_eq(backward.incompatible_adapters, 1)
  assert_true(
    backward.adapters[backward.adapters.length() - 1].changes.contains(
      "removed",
    ),
  )
}

///|
test "CM-27 check_identity_manifest rejects pipe delimiter injection" {
  let m = @identity.identity_manifest()
  let injected = m.to_json().replace(old="\"cost-v1\"", new="\"cost|v1\"")
  let rejected = try {
    let _ = @identity.check_identity_manifest(injected)
    false
  } catch {
    @identity.IdentityCompatMalformed(_) => true
    _ => false
  }
  assert_true(rejected)
}
