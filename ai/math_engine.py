"""Local math & symbolic calculus engine for Modex AI.

Fast path: pure-Python AST evaluator for arithmetic/trig (<1ms, zero imports).
Symbolic path: lazy-imported SymPy for integrals, derivatives, limits, equations,
simplification, factoring, and expansion.
"""

from __future__ import annotations

import ast
import math
import operator
import os
import re
from typing import Any

# ---------------------------------------------------------------- fast AST arithmetic

_BIN_OPS: dict[type[ast.operator], Any] = {
    ast.Add: operator.add,
    ast.Sub: operator.sub,
    ast.Mult: operator.mul,
    ast.Div: operator.truediv,
    ast.FloorDiv: operator.floordiv,
    ast.Mod: operator.mod,
    ast.Pow: operator.pow,
}

_UNARY_OPS: dict[type[ast.unaryop], Any] = {
    ast.UAdd: operator.pos,
    ast.USub: operator.neg,
}

_SAFE_FUNCS: dict[str, Any] = {
    "abs": abs,
    "round": round,
    "min": min,
    "max": max,
    "sqrt": math.sqrt,
    "cbrt": lambda x: math.copysign(abs(x) ** (1.0 / 3.0), x),
    "sin": math.sin,
    "cos": math.cos,
    "tan": math.tan,
    "asin": math.asin,
    "acos": math.acos,
    "atan": math.atan,
    "sinh": math.sinh,
    "cosh": math.cosh,
    "tanh": math.tanh,
    "log": math.log,
    "ln": math.log,
    "log10": math.log10,
    "log2": math.log2,
    "exp": math.exp,
    "floor": math.floor,
    "ceil": math.ceil,
    "factorial": lambda n: math.factorial(int(n)) if 0 <= int(n) <= 170 and int(n) == n else (_ for _ in ()).throw(ValueError("factorial range")),
    "deg": math.degrees,
    "rad": math.radians,
}

_SAFE_CONSTS: dict[str, float] = {
    "pi": math.pi,
    "e": math.e,
    "tau": math.tau,
    "inf": math.inf,
}


def _eval_ast(node: ast.AST, depth: int = 0) -> float:
    if depth > 40:
        raise ValueError("expression too deeply nested")
    if isinstance(node, ast.Expression):
        return _eval_ast(node.body, depth + 1)
    if isinstance(node, ast.Constant) and isinstance(node.value, (int, float)) and not isinstance(node.value, bool):
        return float(node.value)
    if isinstance(node, ast.Name):
        name = node.id.lower()
        if name in _SAFE_CONSTS:
            return _SAFE_CONSTS[name]
        raise ValueError(f"unknown symbol: {node.id}")
    if isinstance(node, ast.UnaryOp) and type(node.op) in _UNARY_OPS:
        return _UNARY_OPS[type(node.op)](_eval_ast(node.operand, depth + 1))
    if isinstance(node, ast.BinOp) and type(node.op) in _BIN_OPS:
        left = _eval_ast(node.left, depth + 1)
        right = _eval_ast(node.right, depth + 1)
        if isinstance(node.op, ast.Pow) and abs(right) > 1000:
            raise ValueError("exponent too large")
        return _BIN_OPS[type(node.op)](left, right)
    if isinstance(node, ast.Call) and isinstance(node.func, ast.Name):
        fn = _SAFE_FUNCS.get(node.func.id.lower())
        if fn is None or node.keywords:
            raise ValueError(f"unknown function: {node.func.id}")
        args = [_eval_ast(a, depth + 1) for a in node.args]
        return float(fn(*args))
    raise ValueError("unsupported expression")


def _format_number(val: float) -> str:
    if math.isnan(val) or math.isinf(val):
        return str(val)
    if abs(val - round(val)) < 1e-12 and abs(val) < 1e15:
        return str(int(round(val)))
    return f"{val:.10g}"


def _preprocess_arithmetic(expr: str) -> str:
    s = expr.strip()
    s = s.replace("×", "*").replace("÷", "/").replace("−", "-").replace("π", "pi")
    s = re.sub(r"(\d+(?:\.\d+)?)\s*%\s*of\s*(\d+(?:\.\d+)?)", r"((\1/100)*\2)", s, flags=re.I)
    s = s.replace("^", "**")
    # Implicit multiplication: 2pi -> 2*pi, 2(3+4) -> 2*(3+4)
    s = re.sub(r"(\d)\s*(pi|tau|\()", r"\1*\2", s, flags=re.I)
    s = re.sub(r"\)\s*(\d|\()", r")*\1", s)
    return s


def try_fast_arithmetic(prompt: str) -> dict[str, Any] | None:
    """Evaluate pure arithmetic/trig expressions without importing SymPy."""
    raw = prompt.strip()
    if not raw or len(raw) > 200:
        return None
    # Strip optional leading "=" or "calc "
    cleaned = re.sub(r"^(?:=|calc(?:ulate)?\s+|eval\s+)", "", raw, flags=re.I).strip()
    if not cleaned:
        return None
    # Must contain at least one digit or known math constant/function and an operator or function call
    if not re.search(r"\d|pi|tau|π", cleaned, re.I):
        return None
    if not re.search(r"[+\-*/^×÷%()]|\b(?:sqrt|cbrt|sin|cos|tan|log|ln|exp|factorial|abs|floor|ceil)\b", cleaned, re.I):
        return None
    # Reject anything with letters that aren't known functions/constants/of
    words = re.findall(r"[A-Za-z_]+", cleaned)
    allowed_words = set(_SAFE_FUNCS) | set(_SAFE_CONSTS) | {"of"}
    if any(w.lower() not in allowed_words for w in words):
        return None
    try:
        py_expr = _preprocess_arithmetic(cleaned)
        tree = ast.parse(py_expr, mode="eval")
        val = _eval_ast(tree)
        formatted = _format_number(val)
        return {
            "ok": True,
            "operation": "evaluate",
            "input": cleaned,
            "result": formatted,
            "numeric": formatted,
            "latex": f"{cleaned} = {formatted}",
        }
    except Exception:
        return None


# ---------------------------------------------------------------- SymPy symbolic math

_SYMBOLIC_PREFIX_RE = re.compile(
    r"^(?:"
    r"(?:integrate|integral(?:\s+of)?|∫)\s+|"
    r"(?:diff(?:erentiate)?|derivative(?:\s+of)?|d/d[a-z])\s+|"
    r"(?:limit(?:\s+of)?|lim)\s+|"
    r"(?:solve|roots(?:\s+of)?)\s+|"
    r"(?:simplify|factor|expand)\s+"
    r")",
    re.I,
)


def looks_like_math(prompt: str) -> bool:
    """True when the prompt is clearly a math/calculus query suitable for local solving."""
    s = prompt.strip()
    if not s or len(s) > 250:
        return False
    if try_fast_arithmetic(s) is not None:
        return True
    if _SYMBOLIC_PREFIX_RE.match(s):
        return True
    # Bare algebraic equation like "x^2 - 5x + 6 = 0"
    if "=" in s and not re.search(r"\b(?:is|are|the|set|volume|theme|open|launch)\b", s, re.I):
        if re.fullmatch(r"[0-9a-zA-Z\s+\-*/^().=]+", s) and re.search(r"[a-zA-Z]", s) and re.search(r"\d|[+\-*/^]", s):
            return True
    return False


_SYMPY_NAMES = frozenset((
    "sin cos tan sec csc cot asin acos atan sinh cosh tanh sqrt log exp abs pi oo inf infinity e E i I "
    "gamma factorial floor ceiling sign").split())
_SYMPY_CHARS = re.compile(r"[0-9A-Za-z \t+\-*/^().,!]*")


def validate_expression(s: str) -> None:
    """Reject anything but plain math before it gets near parse_expr (which evaluates Python text).

    Only digits, letters, arithmetic punctuation and brackets pass; every word must be a known function or
    constant or a single-letter variable; no underscores, quotes, attribute access, subscripts or keywords."""
    if len(s) > 300:
        raise ValueError("expression too long")
    if not _SYMPY_CHARS.fullmatch(s):
        raise ValueError("expression contains characters that are not allowed")
    if re.search(r"\.(?!\d)", s):
        raise ValueError("expression contains characters that are not allowed")
    for w in re.findall(r"[A-Za-z]+", s):
        if w not in _SYMPY_NAMES and len(w) != 1 and not re.fullmatch(r"[a-z]{2,3}", w):  # xy -> x*y
            raise ValueError(f"unknown name: {w}")


def _parse_sympy(expr_str: str) -> Any:
    import sympy as sp
    from sympy.parsing.sympy_parser import (
        convert_xor,
        implicit_multiplication_application,
        parse_expr,
        standard_transformations,
    )

    s = expr_str.strip()
    s = s.replace("×", "*").replace("÷", "/").replace("−", "-").replace("π", "pi").replace("∞", "oo")
    s = re.sub(r"\bln\b", "log", s)
    validate_expression(s)
    local_dict: dict[str, Any] = {c: sp.Symbol(c) for c in "abcdfghjklmnopqrstuvwxyzABCDFGHJKLMNOPQRSTUVWXYZ"}
    local_dict.update({
        "e": sp.E, "E": sp.E, "I": sp.I, "pi": sp.pi, "oo": sp.oo, "inf": sp.oo, "infinity": sp.oo, "i": sp.I,
        "sin": sp.sin, "cos": sp.cos, "tan": sp.tan, "sec": sp.sec, "csc": sp.csc, "cot": sp.cot,
        "asin": sp.asin, "acos": sp.acos, "atan": sp.atan, "sinh": sp.sinh, "cosh": sp.cosh, "tanh": sp.tanh,
        "sqrt": sp.sqrt, "log": sp.log, "exp": sp.exp, "abs": sp.Abs, "gamma": sp.gamma,
        "factorial": sp.factorial, "floor": sp.floor, "ceiling": sp.ceiling, "sign": sp.sign,
    })
    transformations = standard_transformations + (implicit_multiplication_application, convert_xor)
    glob: dict[str, Any] = {}
    exec("from sympy import *", glob)  # noqa: S102 - fixed text; names AND builtins below are restricted
    glob["__builtins__"] = {}
    return parse_expr(s, local_dict=local_dict, global_dict=glob, transformations=transformations)


def _pick_var(expr: Any, var_name: str | None) -> Any:
    import sympy as sp

    if var_name:
        return sp.Symbol(var_name)
    syms = sorted(expr.free_symbols, key=lambda s: s.name)
    for preferred in ("x", "t", "y", "z", "n"):
        for s in syms:
            if s.name == preferred:
                return s
    return syms[0] if syms else sp.Symbol("x")


def _try_numeric(val: Any) -> str | None:
    import sympy as sp

    try:
        if isinstance(val, (list, tuple, set)):
            nums = []
            for item in val:
                ev = sp.N(item, 10)
                if ev.is_real:
                    nums.append(_format_number(float(ev)))
            return ", ".join(nums) if nums else None
        if getattr(val, "free_symbols", None):
            return None
        ev = sp.N(val, 10)
        if ev.is_real and ev.is_finite:
            return _format_number(float(ev))
        return str(ev)
    except Exception:
        return None


def solve_symbolic(
    expression: str,
    operation: str = "auto",
    variable: str | None = None,
    lower: str | None = None,
    upper: str | None = None,
    point: str | None = None,
) -> dict[str, Any]:
    """Solve arithmetic, calculus (integrals, derivatives, limits), or algebra via SymPy."""
    raw = expression.strip()
    if not raw:
        return {"ok": False, "error": "empty expression"}

    if operation == "auto":
        fast = try_fast_arithmetic(raw)
        if fast is not None:
            return fast
    return _run_worker({"expression": raw, "operation": operation, "variable": variable,
                        "lower": lower, "upper": upper, "point": point})


WORKER_TIMEOUT = 8.0


def _run_worker(payload: dict[str, Any]) -> dict[str, Any]:
    """SymPy runs in a throw-away child with a time and memory limit: nothing can hang or eat the machine."""
    import json
    import subprocess
    import sys
    import proc
    try:
        rc, out, err = proc.run([sys.executable, "-I", "-B", os.path.abspath(__file__), "--worker"],
                                input=json.dumps(payload).encode(), timeout=WORKER_TIMEOUT, limit_bytes=2 * 1024 ** 3)
        res = json.loads(out.decode("utf-8", "replace") or "null")
        return res if isinstance(res, dict) else {"ok": False, "error": "Math engine failed."}
    except subprocess.TimeoutExpired:
        return {"ok": False, "error": "That calculation took too long and was stopped."}
    except Exception:
        return {"ok": False, "error": "Math engine failed."}


def _solve_local(expression: str, operation: str = "auto", variable: str | None = None, lower: str | None = None,
                 upper: str | None = None, point: str | None = None) -> dict[str, Any]:
    """The actual SymPy work. Only called inside the worker process."""
    raw = expression.strip()
    if variable is not None and not re.fullmatch(r"[A-Za-z]", variable):
        return {"ok": False, "error": "variable must be a single letter"}
    import sympy as sp

    op = operation.lower().strip()
    body = raw
    var_name = variable

    if op == "auto":
        # Parse natural prefixes
        m = re.match(r"^(?:integrate|integral(?:\s+of)?|∫)\s+(.+)$", body, re.I)
        if m:
            op = "integrate"
            body = m.group(1).strip()
        else:
            m = re.match(r"^(?:diff(?:erentiate)?|derivative(?:\s+of)?)\s+(.+)$", body, re.I)
            if m:
                op = "differentiate"
                body = m.group(1).strip()
            else:
                m = re.match(r"^d/d([a-z])\s+(.+)$", body, re.I)
                if m:
                    op = "differentiate"
                    var_name = var_name or m.group(1)
                    body = m.group(2).strip()
                else:
                    m = re.match(r"^(?:limit(?:\s+of)?|lim)\s+(.+)$", body, re.I)
                    if m:
                        op = "limit"
                        body = m.group(1).strip()
                    else:
                        m = re.match(r"^(?:solve|roots(?:\s+of)?)\s+(.+)$", body, re.I)
                        if m:
                            op = "solve"
                            body = m.group(1).strip()
                        else:
                            m = re.match(r"^(simplify|factor|expand)\s+(.+)$", body, re.I)
                            if m:
                                op = m.group(1).lower()
                                body = m.group(2).strip()
                            elif "=" in body:
                                op = "solve"
                            else:
                                op = "evaluate"

    try:
        if op == "integrate":
            # Extract optional "from A to B"
            if lower is None and upper is None:
                m_bounds = re.search(r"\s+from\s+([^\s]+)\s+to\s+([^\s]+)\s*$", body, re.I)
                if m_bounds:
                    lower, upper = m_bounds.group(1), m_bounds.group(2)
                    body = body[: m_bounds.start()].strip()
            # Extract trailing "dx" / "dt" / "with respect to x"
            m_wrt = re.search(r"(?:\s+with\s+respect\s+to\s+([a-z])|\s*d([a-z]))\s*$", body, re.I)
            if m_wrt:
                var_name = var_name or m_wrt.group(1) or m_wrt.group(2)
                body = body[: m_wrt.start()].strip()
            expr = _parse_sympy(body)
            var = _pick_var(expr, var_name)
            if lower is not None and upper is not None:
                lo_v = _parse_sympy(str(lower))
                hi_v = _parse_sympy(str(upper))
                ans = sp.integrate(expr, (var, lo_v, hi_v))
                res_str = str(ans)
                return {
                    "ok": True,
                    "operation": "definite_integral",
                    "input": raw,
                    "result": res_str,
                    "numeric": _try_numeric(ans),
                    "latex": f"\\int_{{{sp.latex(lo_v)}}}^{{{sp.latex(hi_v)}}} {sp.latex(expr)}\\,d{sp.latex(var)} = {sp.latex(ans)}",
                }
            ans = sp.integrate(expr, var)
            res_str = f"{ans} + C"
            return {
                "ok": True,
                "operation": "integral",
                "input": raw,
                "result": res_str,
                "numeric": None,
                "latex": f"\\int {sp.latex(expr)}\\,d{sp.latex(var)} = {sp.latex(ans)} + C",
            }

        if op in ("differentiate", "diff", "derivative"):
            m_wrt = re.search(r"\s+(?:with\s+respect\s+to|wrt)\s+([a-z])\s*$", body, re.I)
            if m_wrt:
                var_name = var_name or m_wrt.group(1)
                body = body[: m_wrt.start()].strip()
            expr = _parse_sympy(body)
            var = _pick_var(expr, var_name)
            ans = sp.diff(expr, var)
            return {
                "ok": True,
                "operation": "derivative",
                "input": raw,
                "result": str(ans),
                "numeric": _try_numeric(ans),
                "latex": f"\\frac{{d}}{{d{sp.latex(var)}}}\\left({sp.latex(expr)}\\right) = {sp.latex(ans)}",
            }

        if op == "limit":
            if point is None:
                m_lim = re.search(r"\s+(?:as\s+)?([a-z])\s*(?:->|→|to|approaches)\s*([^\s]+)\s*$", body, re.I)
                if m_lim:
                    var_name = var_name or m_lim.group(1)
                    point = m_lim.group(2)
                    body = body[: m_lim.start()].strip()
            expr = _parse_sympy(body)
            var = _pick_var(expr, var_name)
            pt = _parse_sympy(str(point if point is not None else "0"))
            ans = sp.limit(expr, var, pt)
            return {
                "ok": True,
                "operation": "limit",
                "input": raw,
                "result": str(ans),
                "numeric": _try_numeric(ans),
                "latex": f"\\lim_{{{sp.latex(var)} \\to {sp.latex(pt)}}} {sp.latex(expr)} = {sp.latex(ans)}",
            }

        if op == "solve":
            if "=" in body:
                lhs_s, rhs_s = body.split("=", 1)
                eq = sp.Eq(_parse_sympy(lhs_s), _parse_sympy(rhs_s))
                expr_for_var = eq
            else:
                eq = _parse_sympy(body)
                expr_for_var = eq
            var = _pick_var(expr_for_var, var_name)
            sols = sp.solve(eq, var)
            res_str = ", ".join(f"{var} = {s}" for s in sols) if sols else "No solution"
            return {
                "ok": True,
                "operation": "solve",
                "input": raw,
                "result": res_str,
                "numeric": _try_numeric(sols) if sols else None,
                "latex": ",\\; ".join(f"{sp.latex(var)} = {sp.latex(s)}" for s in sols) if sols else "\\emptyset",
            }

        if op in ("simplify", "factor", "expand"):
            expr = _parse_sympy(body)
            fn = {"simplify": sp.simplify, "factor": sp.factor, "expand": sp.expand}[op]
            ans = fn(expr)
            return {
                "ok": True,
                "operation": op,
                "input": raw,
                "result": str(ans),
                "numeric": _try_numeric(ans),
                "latex": sp.latex(ans),
            }

        # Default: evaluate / simplify
        expr = _parse_sympy(body)
        ans = sp.simplify(expr)
        num = _try_numeric(ans)
        return {
            "ok": True,
            "operation": "evaluate",
            "input": raw,
            "result": num if num is not None and str(ans) != num and not ans.is_Integer else str(ans),
            "numeric": num,
            "latex": sp.latex(ans),
        }
    except Exception as exc:
        return {"ok": False, "error": f"Could not solve expression: {str(exc)[:120]}"}


if __name__ == "__main__" and "--worker" in __import__("sys").argv:
    import json
    import sys
    try:
        req = json.loads(sys.stdin.read(20000))
        res = _solve_local(**{k: req.get(k) for k in ("expression", "operation", "variable", "lower", "upper", "point")
                              if req.get(k) is not None})
    except BaseException as exc:  # noqa: BLE001 - worker must always answer with JSON
        res = {"ok": False, "error": f"Could not solve expression: {type(exc).__name__}"}
    sys.stdout.write(json.dumps(res))
