#!/usr/bin/env python3
"""Build the public LIA 0.1 vector JSON and Markdown summary from real runs."""
import argparse
import hashlib
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

try:
    from jsonschema import Draft202012Validator
except ImportError:
    Draft202012Validator = None

ADD_WAT = '(module (func (export "run") (result i32) i32.const 1 i32.const 2 i32.add))'
FILL_WAT = '(module (memory 1) (func (export "run") (param i32) (result i32) i32.const 0 i32.const 0 local.get 0 memory.fill 0 i32.const 0))'
LOOP_WAT = '(module (func (export "run") (result i32) loop br 0 end i32.const 0))'
TRAP_WAT = '(module (func (export "run") (result i32) unreachable))'


def load_generator(path):
    spec = importlib.util.spec_from_file_location("lia_demo_vectors", path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"cannot load vector generator {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def trap_module(generator):
    body = bytes([0x00, 0x00, 0x41, 0x00, 0x0B])
    return generator.module(
        [bytes([0x60, 0x00, 0x01, 0x7F])],
        [bytes([0x00])],
        [],
        [bytes([3]) + b"run" + bytes([0x00, 0x00])],
        body,
    )


def conclusions(manifest):
    return {item["dimension"]: item["outcome"] for item in manifest["comparisons"]}


def case_summary(name, arguments, fuel, expected_exit, manifest):
    liwenfuel, ric = manifest["sources"]
    execution = manifest["execution"]
    original = execution["original"]
    metered = execution["metered"]
    bound = liwenfuel["bound"]
    loop_boundary = {"status": "not-applicable"}
    if bound["type"] == "Unbounded" and bound["reason"] == "Loop":
        loop_boundary = {
            "status": "unbounded",
            "reason": bound["reason"],
            "budget": fuel,
            "fuel_used": metered["fuel_used"] if metered else None,
            "fuel_after": metered["fuel_after"] if metered else None,
            "metered_class": metered["class"] if metered else None,
        }
    return {
        "name": name,
        "arguments": arguments,
        "fuel_budget": fuel,
        "expected_adapter_exit": expected_exit,
        "adapter_exit": manifest["exit_code"],
        "module": manifest["module"],
        "coverage": {"liwenfuel": liwenfuel["coverage"], "ric-v0": ric["coverage"]},
        "dynamic_cost": {
            "bound": bound,
            "fuel_used": metered["fuel_used"] if metered else None,
            "fuel_after": metered["fuel_after"] if metered else None,
        },
        "loop_boundary": loop_boundary,
        "exception_path": {
            "original_class": original["class"] if original else None,
            "metered_class": metered["class"] if metered else None,
            "original_trapped": original["trapped"] if original else None,
            "metered_trapped": metered["trapped"] if metered else None,
            "instrumentation_semantics": execution["semantics"],
        },
        "verification": {"liwenfuel": liwenfuel["verification"], "ric-v0": ric["verification"]},
        "conclusions": conclusions(manifest),
        "manifest": manifest,
    }


def run_case(args, schema_validator, name, module, arguments, fuel, expected_exit, extra=()):
    output = args.work / f"{name}.json"
    command = [
        sys.executable, str(args.adapter),
        "--module", str(module),
        "--cli", str(args.cli),
        "--wasm-tools", str(args.wasm_tools),
        "--out", str(output),
        "--bound-export", "run",
        "--invoke", "run",
        "--fuel", str(fuel),
        "--stable-argv",
    ]
    for value in arguments:
        command += ["--arg", str(value)]
    command += list(extra)
    # Public vectors execute only V8; optional engine discovery must not change the asset.
    env = os.environ.copy()
    env.pop("LIWENFUEL_WASM5", None)
    env.pop("LIWENFUEL_WASMOON", None)
    env.pop("LIWENFUEL_WASMTIME", None)
    process = subprocess.run(command, capture_output=True, text=True, timeout=60, env=env)
    if not output.exists():
        raise RuntimeError(f"{name}: adapter produced no manifest\n{process.stderr}")
    manifest = json.loads(output.read_text(encoding="utf-8"))
    errors = list(schema_validator.iter_errors(manifest))
    if errors:
        raise RuntimeError(f"{name}: invalid manifest: {errors[0].json_path}: {errors[0].message}")
    if process.returncode != expected_exit or manifest["exit_code"] != expected_exit:
        raise RuntimeError(f"{name}: expected exit {expected_exit}, got process={process.returncode} manifest={manifest['exit_code']}")
    if manifest["module"]["sha256"] != hashlib.sha256(module.read_bytes()).hexdigest():
        raise RuntimeError(f"{name}: module identity changed before aggregation")
    if manifest["sources"][0]["verification"]["ok"] is not True:
        raise RuntimeError(f"{name}: LIWENFuel verification did not pass")
    return case_summary(name, [str(value) for value in arguments], fuel, expected_exit, manifest)


def display(value):
    return "未测" if value is None else str(value)


def markdown(report):
    lines = [
        "# LIA 0.1 公开向量实测汇总",
        "",
        "本文件由 `examples/lia/build_report.py` 调用真实 CLI 与 wasm-tools 生成；"
        "每个案例的完整 Manifest、原始 stdout/stderr、退出码和未修改的 CLI JSON 报告见 "
        "`examples/lia/public-vectors.json`。",
        "",
        f"实测分母：{report['denominator']['vector_families']} 个向量族、"
        f"{report['denominator']['cases']} 个案例、{report['denominator']['schema_validated_manifests']} 份通过 Schema 的 Manifest。",
        "",
        "## 向量来源与字节身份",
        "",
        "| 向量 | 来源 | 生成物 | 字节 | SHA-256 |",
        " --- | --- | --- | ---: | --- |",
    ]
    for vector in report["vectors"]:
        lines.append(f"| `{vector['id']}` | {vector['source']} | `{vector['artifact']}` | {vector['bytes']} | `{vector['sha256']}` |")
    lines += [
        "",
        "WAT 是生成字节的可读来源；`fill.wasm` 与 `loop.wasm` 直接复用 "
        "`demo/gen_vectors.py`，`trap.wasm` 由 `build_report.py::trap_module` 确定性生成。",
        "",
        "## 逐案例观测",
        "",
        "| 向量/案例 | 参数；预算 | 计量覆盖 | 动态成本/上界 | 循环边界 | 异常路径 | 验证 | adapter 退出 |",
        " | --- | --- | --- | --- | --- | --- | ---: |",
    ]
    for vector in report["vectors"]:
        for case in vector["cases"]:
            lf = case["coverage"]["liwenfuel"]
            ric = case["coverage"]["ric-v0"]
            sites = lf["dynamic_sites"]
            coverage = (f"LF opcodes={display(lf['opcodes_covered'])}, funcs={display(lf['functions'])}, "
                        f"points={display(lf['charge_points'])}, "
                        f"dyn(grow/bulk8/bulk1)={sites['grow']}/{sites['bulk8']}/{sites['bulk1']}; "
                        f"RIC instructions={display(ric['instructions'])}")
            bound = case["dynamic_cost"]["bound"]
            if bound["type"] == "Conditional":
                cost = f"{bound['expression']}；实测 {display(case['dynamic_cost']['fuel_used'])}"
            elif bound["type"] == "Bounded":
                cost = f"Bounded({bound['value']})；实测 {display(case['dynamic_cost']['fuel_used'])}"
            else:
                cost = f"{bound['type']}({display(bound['reason'])})；实测 {display(case['dynamic_cost']['fuel_used'])}"
            loop = case["loop_boundary"]
            loop_text = "不适用"
            if loop["status"] == "unbounded":
                loop_text = f"Unbounded(Loop)；预算 {loop['budget']}，用量 {display(loop['fuel_used'])}，余额 {display(loop['fuel_after'])}，{loop['metered_class']}"
            exception = case["exception_path"]
            exception_text = f"original={display(exception['original_class'])}；metered={display(exception['metered_class'])}；{exception['instrumentation_semantics']}"
            verification = case["verification"]
            verify_text = f"LF {verification['liwenfuel']['level']} ok={verification['liwenfuel']['ok']}；RIC binary-validation ok={verification['ric-v0']['ok']}"
            parameter_text = ",".join(case["arguments"]) if case["arguments"] else "无参数"
            lines.append(f"| `{vector['id']}/{case['name']}` | {parameter_text}；{case['fuel_budget']} | {coverage} | {cost} | {loop_text} | {exception_text} | {verify_text} | {case['adapter_exit']} |")
    lines += [
        "",
        "## 四级结论",
        "",
        "| 向量/案例 | format | module identity | rule identity | semantics | fuel values |",
        " | --- | --- | --- | --- | --- |",
    ]
    for vector in report["vectors"]:
        for case in vector["cases"]:
            result = case["conclusions"]
            lines.append(
                f"| `{vector['id']}/{case['name']}` | `{result['format']}` | `{result['module_identity']}` | "
                f"`{result['rule_identity']}` | `{result['semantics']}` | `{result['fuel_values']}` |"
            )
    lines += [
        "",
        "## 边界",
        "",
        "- RIC 只做静态指令计数与二进制验证，不执行模块；跨工具 `semantics` 保持 `not-assessed`。",
        "- 公开向量固定 V8 子环境，不把可选 wasm5 引擎发现写入版本化报告。",
        "- `execution.instrumentation_semantics` 只比较同一向量原始模块与插桩模块的实际返回、trap 和耗尽结果。",
        "- cost-v1 的 Fuel 与 ric-v0 的指令条数单位不同，`fuel_values` 永远 `not-comparable`。",
        "- 循环案例只执行插桩模块；预算 20 是调用前写入值，实测用量 22 保留分段预扣造成的超支。",
        "- 异常路径使用核心 Wasm `unreachable`；spec 仍把 exception handling 列为不支持。",
        "- 邀请外部工具作者审阅向量尚未完成，本报告不是合作或第三方采纳成果。",
        "",
        "## 复现",
        "",
        "```sh",
        "python3 examples/lia/build_report.py \\",
        "  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \\",
        "  --wasm-tools temp/tools/cargo-bin/bin/wasm-tools",
        "python3 script/lia_test.py",
        "```",
        "",
    ]
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--adapter", default="examples/lia/lia_adapter.py")
    parser.add_argument("--cli", default="_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe")
    parser.add_argument("--wasm-tools", default="temp/tools/cargo-bin/bin/wasm-tools")
    parser.add_argument("--add", default="examples/add.wasm")
    parser.add_argument("--vector-generator", default="demo/gen_vectors.py")
    parser.add_argument("--vector-dir", default="examples/lia/vectors")
    parser.add_argument("--schema", default="contracts/schemas/lia-manifest.schema.json")
    parser.add_argument("--out-json", default="examples/lia/public-vectors.json")
    parser.add_argument("--out-md", default="_build/evidence/lia-public-vectors.md")
    args = parser.parse_args()
    if Draft202012Validator is None:
        print("lia report: not executed (python3 jsonschema unavailable)", file=sys.stderr)
        return 77
    schema = json.loads(Path(args.schema).read_text(encoding="utf-8"))
    Draft202012Validator.check_schema(schema)
    validator = Draft202012Validator(schema)
    args._workspace = tempfile.TemporaryDirectory(prefix="lia-report-")
    args.work = Path(args._workspace.name)
    args.work.mkdir(parents=True, exist_ok=True)
    generator = load_generator(args.vector_generator)
    args.vector_work = Path(args.vector_dir)
    args.vector_work.mkdir(parents=True, exist_ok=True)
    add = Path(args.add)
    fill = args.vector_work / "fill.wasm"
    loop = args.vector_work / "loop.wasm"
    trap = args.vector_work / "trap.wasm"
    fill.write_bytes(generator.fill())
    loop.write_bytes(generator.loop())
    trap.write_bytes(trap_module(generator))

    vectors = []

    def vector(vector_id, source, wat, module, cases):
        data = module.read_bytes()
        artifact = module.resolve().relative_to(Path.cwd().resolve()).as_posix()
        vectors.append({
            "id": vector_id,
            "source": source,
            "artifact": artifact,
            "wat": wat,
            "bytes": len(data),
            "sha256": hashlib.sha256(data).hexdigest(),
            "cases": cases,
        })

    add_cases = [run_case(args, validator, "add", add, [], 100, 0)]
    vector("add", "examples/add.wasm", ADD_WAT, add, add_cases)
    fill_cases = [run_case(args, validator, f"fill-n{value}", fill, [value], 1000, 0,
                           ["--param", "0:0:1024"]) for value in (0, 8, 9, 1024)]
    vector("memory.fill", "demo/gen_vectors.py::fill", FILL_WAT, fill, fill_cases)
    loop_cases = [run_case(args, validator, "loop-budget-20", loop, [], 20, 20,
                           ["--no-original-run"])]
    vector("loop", "demo/gen_vectors.py::loop", LOOP_WAT, loop, loop_cases)
    trap_cases = [run_case(args, validator, "unreachable", trap, [], 100, 22)]
    vector("trap", "examples/lia/build_report.py::trap_module", TRAP_WAT, trap, trap_cases)

    cases = [case for item in vectors for case in item["cases"]]
    report = {
        "lia_version": "0.1",
        "schema_version": "lia-vector-report-v1",
        "manifest_schema": args.schema,
        "generated_by": {"tool": "examples/lia/build_report.py", "version": "0.1"},
        "denominator": {
            "vector_families": len(vectors),
            "cases": len(cases),
            "adapter_manifests": len(cases),
            "schema_validated_manifests": len(cases),
        },
        "vectors": vectors,
        "limitations": [
            "RIC does not execute modules; cross-tool semantics is not-assessed.",
            "Fuel and instruction counts use different cost models and are not-comparable.",
            "The loop case executes only the metered module.",
            "The trap vector uses core unreachable, not exception-handling instructions.",
            "External author review has not happened and is not claimed.",
        ],
    }
    json_output = Path(args.out_json)
    md_output = Path(args.out_md)
    json_output.parent.mkdir(parents=True, exist_ok=True)
    md_output.parent.mkdir(parents=True, exist_ok=True)
    json_output.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    md_output.write_text(markdown(report), encoding="utf-8")
    print(f"wrote {json_output} and {md_output}: {len(vectors)} vectors, {len(cases)} cases, {len(cases)} schema-valid manifests")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, RuntimeError, subprocess.TimeoutExpired) as error:
        print(f"lia report: fail-closed: {error}", file=sys.stderr)
        sys.exit(70)
