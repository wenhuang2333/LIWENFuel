///|
/// Minimal consumer: read one Wasm module and use only the facade package.
fn main {
  let args = @env.args()
  if args.length() < 2 {
    println("usage: facade_consumer <module.wasm>")
    return
  }
  let path = args[1]
  let input = try @fs.read_file_to_bytes(path) catch {
    _ => {
      println("read failed: " + path)
      @sys.exit((1 : Int32))
      return
    }
  }

  let bound = @facade.bound(input)
  println("bound_exports=" + bound.exports.length().to_string())

  let metered = @facade.instrument_default(input)
  println("charge_points=" + metered.charge_points.to_string())
  println("metered_bytes=" + metered.bytes.length().to_string())

  let verified = @facade.verify(metered.bytes, original=input)
  println("verified=" + verified.ok.to_string())
  println("verification_level=" + verified.verification_level)

  let manifest = @facade.identity_manifest()
  println("identity_entries=" + manifest.identities.length().to_string())
}
