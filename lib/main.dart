import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() => runApp(const CalculatorApp());

class CalculatorApp extends StatelessWidget {
  const CalculatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Calculator',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: const CalculatorPage(),
    );
  }
}

class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key});

  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  String _expr = '';
  String _display = '0';

  // Option 1: Calculation History
  final List<String> _history = []; // "expr = result"

  // --- Button layout (4 columns) ---
  final List<List<_CalcBtn>> _rows = [
    [
      _CalcBtn('C', kind: _BtnKind.command),
      _CalcBtn('±', kind: _BtnKind.command),
      _CalcBtn('%', kind: _BtnKind.op),
      _CalcBtn('÷', kind: _BtnKind.op),
    ],
    [
      _CalcBtn('7', kind: _BtnKind.digit),
      _CalcBtn('8', kind: _BtnKind.digit),
      _CalcBtn('9', kind: _BtnKind.digit),
      _CalcBtn('×', kind: _BtnKind.op),
    ],
    [
      _CalcBtn('4', kind: _BtnKind.digit),
      _CalcBtn('5', kind: _BtnKind.digit),
      _CalcBtn('6', kind: _BtnKind.digit),
      _CalcBtn('−', kind: _BtnKind.op),
    ],
    [
      _CalcBtn('1', kind: _BtnKind.digit),
      _CalcBtn('2', kind: _BtnKind.digit),
      _CalcBtn('3', kind: _BtnKind.digit),
      _CalcBtn('+', kind: _BtnKind.op),
    ],
    [
      _CalcBtn('√', kind: _BtnKind.command),
      _CalcBtn('0', kind: _BtnKind.digit),
      _CalcBtn('.', kind: _BtnKind.digit),
      _CalcBtn('=', kind: _BtnKind.equals),
    ],
    [
      _CalcBtn('⌫', kind: _BtnKind.backspace),
      _CalcBtn('History', kind: _BtnKind.history),
    ],
  ];

  // --- Helpers ---
  bool _isOperator(String s) => s == '+' || s == '−' || s == '×' || s == '÷';
  bool _isDigit(String s) => RegExp(r'^[0-9]$').hasMatch(s);
  bool _isDot(String s) => s == '.';

  String _normalizeExpr(String e) {
    return e
        .replaceAll('−', '-')
        .replaceAll('×', '*')
        .replaceAll('÷', '/');
  }

  String _prettyNumber(double x) {
    // Avoid "6.0" -> "6" while keeping decimals when needed.
    if (x.isNaN) return 'Error';
    if (x.isInfinite) return 'Error';
    final s = x.toStringAsPrecision(15);
    // trim trailing zeros
    final trimmed = s.contains('.')
        ? s.replaceFirst(RegExp(r'\.?0+$'), '')
        : s;
    return trimmed;
  }

  String _lastNumberToken(String e) {
    // returns the trailing numeric token (with optional leading -)
    // Example: "12+3.4" -> "3.4", "12+-3.4" -> "-3.4" (handled by expression rules below)
    final m = RegExp(r'(-?\d+(\.\d+)?)$').firstMatch(e);
    return m?.group(0) ?? '';
  }

  bool _currentNumberHasDot() {
    final last = _lastNumberToken(_expr);
    return last.contains('.');
  }

  void _setError(String msg) {
    setState(() {
      _display = msg;
    });
  }

  // --- Input handlers ---
  void _tap(String label) {
    if (label == 'C') return _clearAll();
    if (label == '=') return _evaluateAndCommit();
    if (label == '±') return _toggleSign();
    if (label == '√') return _sqrtCurrent();
    if (label == 'History') return _openHistorySheet();
    if (label == '⌫') return _backspace();

    if (_isDigit(label)) return _appendDigit(label);
    if (_isDot(label)) return _appendDot();
    if (_isOperator(label) || label == '%') return _appendOperatorOrPercent(label);

    // fallback
  }

  // Option 3: Backspace/Delete
  void _backspace() {
    if (_expr.isEmpty) return;
    setState(() {
      _expr = _expr.substring(0, _expr.length - 1);
      _display = _expr.isEmpty ? '0' : _expr;
    });
  }

  void _clearAll() {
    setState(() {
      _expr = '';
      _display = '0';
    });
  }

  void _appendDigit(String d) {
    setState(() {
      // If display currently shows "Error", start fresh
      if (_display == 'Error') {
        _expr = '';
        _display = '0';
      }

      // Prevent leading zeros like "0002" (allow "0." etc)
      final lastToken = _lastNumberToken(_expr);
      final atStartOrAfterOp = _expr.isEmpty ||
          _isOperator(_expr[_expr.length - 1]) ||
          _expr[_expr.length - 1] == '(';

      if (atStartOrAfterOp) {
        // new number
        _expr += d;
      } else {
        // if token is exactly "0" (or "-0") without dot, replace with digit
        if ((lastToken == '0' || lastToken == '-0') && !lastToken.contains('.')) {
          _expr = _expr.substring(0, _expr.length - 1) + d;
        } else {
          _expr += d;
        }
      }

      _display = _expr;
    });
  }

  // Graduate/decimal rule: block multiple dots in one number
  void _appendDot() {
    setState(() {
      if (_display == 'Error') {
        _expr = '';
        _display = '0';
      }

      // If start or after operator, assume "0."
      final atStartOrAfterOp = _expr.isEmpty || _isOperator(_expr[_expr.length - 1]);
      if (atStartOrAfterOp) {
        _expr += '0.';
        _display = _expr;
        return;
      }

      if (_currentNumberHasDot()) return; // block multiple decimals
      _expr += '.';
      _display = _expr;
    });
  }

  void _appendOperatorOrPercent(String op) {
    setState(() {
      if (_display == 'Error') {
        _expr = '';
        _display = '0';
      }

      if (op == '%') {
        // Treat % as postfix: applies to the current number (x -> x/100).
        // Only valid if expression ends with a number.
        final last = _lastNumberToken(_expr);
        if (last.isEmpty) return;
        _expr += '%';
        _display = _expr;
        return;
      }

      // For binary operators: replace if last char already operator
      if (_expr.isEmpty) return; // don’t start with +,*,/
      final lastChar = _expr[_expr.length - 1];
      if (_isOperator(lastChar)) {
        _expr = _expr.substring(0, _expr.length - 1) + op;
      } else if (lastChar == '.') {
        // If ended on '.', append '0' then operator
        _expr += '0$op';
      } else if (lastChar == '%') {
        // ok: percent already postfix; allow operator next
        _expr += op;
      } else {
        _expr += op;
      }

      _display = _expr;
    });
  }

  // Option 2: plus/minus toggle
  void _toggleSign() {
    // Toggle sign of the current trailing number token.
    final last = _lastNumberToken(_expr);
    if (last.isEmpty) return;

    setState(() {
      final startIndex = _expr.length - last.length;
      if (last.startsWith('-')) {
        _expr = _expr.substring(0, startIndex) + last.substring(1);
      } else {
        _expr = _expr.substring(0, startIndex) + '-$last';
      }
      _display = _expr;
    });
  }

  // Option 2: sqrt
  void _sqrtCurrent() {
    // Apply sqrt to current trailing number token (must exist).
    final last = _lastNumberToken(_expr);
    if (last.isEmpty) return;
    final v = double.tryParse(last);
    if (v == null) return;
    if (v < 0) return _setError('Error');

    setState(() {
      final startIndex = _expr.length - last.length;
      final r = math.sqrt(v);
      _expr = _expr.substring(0, startIndex) + _prettyNumber(r);
      _display = _expr;
    });
  }

  // Option 1: History modal
  void _openHistorySheet() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) {
        return SafeArea(
          child: Column(
            children: [
              ListTile(
                title: const Text('History'),
                trailing: TextButton(
                  onPressed: () {
                    setState(() => _history.clear());
                    Navigator.pop(context);
                  },
                  child: const Text('Clear'),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _history.isEmpty
                    ? const Center(child: Text('No history yet.'))
                    : ListView.separated(
                        itemCount: _history.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final item = _history[_history.length - 1 - i]; // newest on top
                          return ListTile(
                            title: Text(item),
                            subtitle: const Text('Tap to reuse result'),
                            onTap: () {
                              // Reuse result (part after '=')
                              final parts = item.split('=');
                              final result = parts.length >= 2 ? parts.last.trim() : '';
                              setState(() {
                                _expr = result == 'Error' ? '' : result;
                                _display = _expr.isEmpty ? '0' : _expr;
                              });
                              Navigator.pop(context);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- Evaluation ---
  void _evaluateAndCommit() {
    if (_expr.isEmpty) return;

    // Don’t evaluate if ends with operator or dot
    final last = _expr[_expr.length - 1];
    if (_isOperator(last) || last == '.') return;

    final normalized = _normalizeExpr(_expr);

    try {
      final value = _evalExpression(normalized);
      final result = _prettyNumber(value);

      setState(() {
        _display = result;

        // Option 1: add to history
        _history.add('$_expr = $result');

        // Keep result as new expr so user can continue calculating
        _expr = result == 'Error' ? '' : result;
      });
    } catch (_) {
      _setError('Error');
    }
  }

  // Handles:
  // - numbers (decimals, negatives)
  // - binary ops + - * /
  // - postfix % (convert last number to /100 before applying precedence)
  //
  // Uses Shunting-yard -> RPN -> evaluate
  double _evalExpression(String expr) {
    final tokens = _tokenize(expr);
    final rpn = _toRpn(tokens);
    return _evalRpn(rpn);
  }

  List<String> _tokenize(String expr) {
    final tokens = <String>[];
    int i = 0;

    bool isUnaryMinusPosition() {
      if (tokens.isEmpty) return true;
      final prev = tokens.last;
      return prev == '+' || prev == '-' || prev == '*' || prev == '/' || prev == '(';
    }

    while (i < expr.length) {
      final ch = expr[i];

      if (ch.trim().isEmpty) {
        i++;
        continue;
      }

      // number (with optional unary -)
      if (RegExp(r'[0-9.]').hasMatch(ch) || (ch == '-' && isUnaryMinusPosition())) {
        final sb = StringBuffer();
        if (ch == '-') {
          sb.write('-');
          i++;
        }
        bool hasDot = false;

        while (i < expr.length) {
          final c = expr[i];
          if (c == '.') {
            if (hasDot) break; // stop at second dot (invalid)
            hasDot = true;
            sb.write(c);
            i++;
            continue;
          }
          if (RegExp(r'[0-9]').hasMatch(c)) {
            sb.write(c);
            i++;
            continue;
          }
          break;
        }

        final numStr = sb.toString();
        if (numStr == '-' || numStr == '.' || numStr == '-.') {
          throw FormatException('Bad number');
        }
        tokens.add(numStr);

        // postfix percent(s) immediately after number: "50%%" allowed but silly; apply each.
        while (i < expr.length && expr[i] == '%') {
          tokens.add('%');
          i++;
        }
        continue;
      }

      // operators
      if (ch == '+' || ch == '-' || ch == '*' || ch == '/' || ch == '%' || ch == '(' || ch == ')') {
        tokens.add(ch);
        i++;
        continue;
      }

      throw FormatException('Unknown token: $ch');
    }

    return tokens;
  }

  int _precedence(String op) {
    switch (op) {
      case '%':
        return 3; // postfix: highest
      case '*':
      case '/':
        return 2;
      case '+':
      case '-':
        return 1;
      default:
        return 0;
    }
  }

  bool _isRightAssociative(String op) {
    // all our binary ops are left-associative; postfix % handled specially.
    return false;
  }

  List<String> _toRpn(List<String> tokens) {
    final output = <String>[];
    final stack = <String>[];

    for (final t in tokens) {
      final isNumber = double.tryParse(t) != null;

      if (isNumber) {
        output.add(t);
        continue;
      }

      if (t == '%') {
        // postfix: just push to output immediately (acts on previous value)
        output.add(t);
        continue;
      }

      if (t == '(') {
        stack.add(t);
        continue;
      }

      if (t == ')') {
        while (stack.isNotEmpty && stack.last != '(') {
          output.add(stack.removeLast());
        }
        if (stack.isEmpty) throw FormatException('Mismatched parens');
        stack.removeLast(); // pop '('
        continue;
      }

      // binary operator
      while (stack.isNotEmpty) {
        final top = stack.last;
        if (top == '(') break;
        final pTop = _precedence(top);
        final pT = _precedence(t);

        if (pTop > pT || (pTop == pT && !_isRightAssociative(t))) {
          output.add(stack.removeLast());
        } else {
          break;
        }
      }
      stack.add(t);
    }

    while (stack.isNotEmpty) {
      final top = stack.removeLast();
      if (top == '(') throw FormatException('Mismatched parens');
      output.add(top);
    }

    return output;
  }

  double _evalRpn(List<String> rpn) {
    final stack = <double>[];

    for (final t in rpn) {
      final num = double.tryParse(t);
      if (num != null) {
        stack.add(num);
        continue;
      }

      if (t == '%') {
        if (stack.isEmpty) throw FormatException('Bad %');
        final a = stack.removeLast();
        stack.add(a / 100.0);
        continue;
      }

      // binary
      if (stack.length < 2) throw FormatException('Bad op');
      final b = stack.removeLast();
      final a = stack.removeLast();

      switch (t) {
        case '+':
          stack.add(a + b);
          break;
        case '-':
          stack.add(a - b);
          break;
        case '*':
          stack.add(a * b);
          break;
        case '/':
          if (b == 0) throw const FormatException('Div by zero');
          stack.add(a / b);
          break;
        default:
          throw FormatException('Unknown op: $t');
      }
    }

    if (stack.length != 1) throw FormatException('Bad expression');
    return stack.single;
  }

  // --- UI ---
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 800;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calculator'),
        actions: [
          IconButton(
            tooltip: 'History',
            onPressed: _openHistorySheet,
            icon: const Icon(Icons.history),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isWide ? 520 : 420),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _DisplayCard(
                  expression: _expr,
                  display: _display,
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: _ButtonGrid(
                    rows: _rows,
                    onTap: _tap,
                    onLongPress: (label) {
                      // Long press behavior:
                      // - long press ⌫ -> clear all
                      if (label == '⌫') _clearAll();
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DisplayCard extends StatelessWidget {
  final String expression;
  final String display;

  const _DisplayCard({
    required this.expression,
    required this.display,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.black.withOpacity(0.25),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            expression.isEmpty ? ' ' : expression,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 16,
              color: Colors.white.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            display,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 44,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ButtonGrid extends StatelessWidget {
  final List<List<_CalcBtn>> rows;
  final void Function(String label) onTap;
  final void Function(String label) onLongPress;

  const _ButtonGrid({
    required this.rows,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: rows.map((row) {
        // Special row for History: make it span 4 columns cleanly
        if (row.length == 2 && row[0].label == '⌫') {
          return Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _CalcButton(
                    btn: row[0],
                    onTap: () => onTap(row[0].label),
                    onLongPress: () => onLongPress(row[0].label),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: _CalcButton(
                    btn: row[1],
                    onTap: () => onTap(row[1].label),
                    onLongPress: null,
                  ),
                ),
              ],
            ),
          );
        }

        return Expanded(
          child: Row(
            children: row.map((btn) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: _CalcButton(
                    btn: btn,
                    onTap: () => onTap(btn.label),
                    onLongPress: btn.kind == _BtnKind.backspace
                        ? () => onLongPress(btn.label)
                        : null,
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }
}

class _CalcButton extends StatelessWidget {
  final _CalcBtn btn;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _CalcButton({
    required this.btn,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isOp = btn.kind == _BtnKind.op || btn.kind == _BtnKind.equals;
    final isCommand = btn.kind == _BtnKind.command || btn.kind == _BtnKind.backspace || btn.kind == _BtnKind.history;

    final bg = isOp
        ? Colors.deepPurple.withOpacity(0.9)
        : isCommand
            ? Colors.white.withOpacity(0.10)
            : Colors.white.withOpacity(0.06);

    final fg = isOp ? Colors.white : Colors.white.withOpacity(0.95);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Center(
          child: Text(
            btn.label,
            style: TextStyle(
              fontSize: btn.kind == _BtnKind.history ? 16 : 22,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

enum _BtnKind { digit, op, equals, command, backspace, history }

class _CalcBtn {
  final String label;
  final _BtnKind kind;

  const _CalcBtn(this.label, {required this.kind});
}