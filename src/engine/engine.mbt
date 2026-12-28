///|
/// 引擎值（与 LFS-1 的 ABI 类型对应）。
pub(all) enum Value {
  /// i32
  I32(Int32)
  /// i64
  I64(Int64)
  /// f32 原始位模式
  F32(Int32)
  /// f64 原始位模式
  F64(Int64)
}

///|
/// 调用结果。
pub(all) enum CallOutcome {
  /// 正常返回
  Returned(Array[Value])
  /// trap，携带原因
  Trapped(String)
}

///|
/// 引擎错误（实例化失败、签名不符等）。
pub(all) suberror EngineError {
  /// 模块无法实例化
  InstantiateFailed(String)
  /// 调用或读取失败
  CallFailed(String)
  /// 引擎不支持的操作
  Unsupported(String)
}

///|
/// 引擎错误描述。
pub fn EngineError::describe(self : EngineError) -> String {
  match self {
    EngineError::InstantiateFailed(m) => "instantiate failed: " + m
    EngineError::CallFailed(m) => "call failed: " + m
    EngineError::Unsupported(m) => "unsupported: " + m
  }
}

///|
/// 一次执行的观察结果（DOC-06 §6.6 的 `CallOutcome` 加燃料与状态读数）。
pub(all) struct RunObservation {
  /// 调用结果
  outcome : CallOutcome
  /// `__lf_fuel_get` 读数（调用后同一实例）
  fuel_after : Int64?
  /// `__lf_status` 读数
  status : Int32?
}
