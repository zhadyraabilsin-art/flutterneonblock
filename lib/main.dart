import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const NeonBlockApp());
}

class NeonBlockApp extends StatelessWidget {
  const NeonBlockApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Neon Block Drop',
      theme: ThemeData.dark(useMaterial3: true),
      home: const BlockDropScreen(),
    );
  }
}

class _Piece {
  List<Point<int>> blocks;
  final Color color;
  Point<int> origin;

  _Piece({required this.blocks, required this.color, required this.origin});
}

class BlockDropScreen extends StatefulWidget {
  const BlockDropScreen({super.key});

  @override
  State<BlockDropScreen> createState() => _BlockDropScreenState();
}

class _BlockDropScreenState extends State<BlockDropScreen> {
  static const int _rows = 20;
  static const int _cols = 10;

  static final List<(List<Point<int>>, Color)> _templates = [
    (
      [
        const Point(-1, 0),
        const Point(0, 0),
        const Point(1, 0),
        const Point(2, 0),
      ],
      const Color(0xFF38BDF8),
    ), // I
    (
      [
        const Point(0, 0),
        const Point(1, 0),
        const Point(0, 1),
        const Point(1, 1),
      ],
      const Color(0xFFFACC15),
    ), // O
    (
      [
        const Point(-1, 0),
        const Point(0, 0),
        const Point(1, 0),
        const Point(0, 1),
      ],
      const Color(0xFFA855F7),
    ), // T
    (
      [
        const Point(-1, 0),
        const Point(0, 0),
        const Point(1, 0),
        const Point(1, 1),
      ],
      const Color(0xFFF97316),
    ), // L
    (
      [
        const Point(-1, 0),
        const Point(0, 0),
        const Point(1, 0),
        const Point(-1, 1),
      ],
      const Color(0xFF3B82F6),
    ), // J
    (
      [
        const Point(0, 0),
        const Point(1, 0),
        const Point(-1, 1),
        const Point(0, 1),
      ],
      const Color(0xFF10B981),
    ), // S
    (
      [
        const Point(-1, 0),
        const Point(0, 0),
        const Point(0, 1),
        const Point(1, 1),
      ],
      const Color(0xFFF43F5E),
    ), // Z
  ];

  late List<List<Color?>> _board;
  _Piece? _current;
  late int _nextTemplateIdx;
  int _score = 0;
  int _bestScore = 0;
  int _lines = 0;
  bool _isPlaying = false;
  bool _isGameOver = false;
  Timer? _timer;
  final Random _rng = Random();

  @override
  void initState() {
    super.initState();
    _initGame();
  }

  void _initGame() {
    _timer?.cancel();
    _board = List.generate(_rows, (_) => List.filled(_cols, null));
    _nextTemplateIdx = _rng.nextInt(_templates.length);
    _score = 0;
    _lines = 0;
    _isGameOver = false;
    _isPlaying = true;
    _spawnPiece();
    _startTimer();
    setState(() {});
  }

  void _startTimer() {
    _timer?.cancel();
    final level = (_lines ~/ 5) + 1;
    final delayMs = max(140, 520 - (level - 1) * 45);
    _timer = Timer.periodic(Duration(milliseconds: delayMs), (_) {
      if (!mounted || !_isPlaying) return;
      _moveDown();
    });
  }

  void _spawnPiece() {
    final tpl = _templates[_nextTemplateIdx];
    _nextTemplateIdx = _rng.nextInt(_templates.length);
    final piece = _Piece(
      blocks: List<Point<int>>.from(tpl.$1),
      color: tpl.$2,
      origin: const Point(4, 1),
    );

    if (!_isValidPosition(piece.blocks, piece.origin)) {
      _timer?.cancel();
      HapticFeedback.heavyImpact();
      setState(() {
        _isPlaying = false;
        _isGameOver = true;
      });
    } else {
      _current = piece;
    }
  }

  bool _isValidPosition(List<Point<int>> blocks, Point<int> origin) {
    for (final b in blocks) {
      final gx = origin.x + b.x;
      final gy = origin.y + b.y;
      if (gx < 0 || gx >= _cols || gy < 0 || gy >= _rows) return false;
      if (_board[gy][gx] != null) return false;
    }
    return true;
  }

  void _moveHorizontal(int dx) {
    if (!_isPlaying || _current == null) return;
    final nextOrigin = Point(_current!.origin.x + dx, _current!.origin.y);
    if (_isValidPosition(_current!.blocks, nextOrigin)) {
      HapticFeedback.selectionClick();
      setState(() => _current!.origin = nextOrigin);
    }
  }

  void _rotatePiece() {
    if (!_isPlaying || _current == null) return;
    // Skip rotation for O-block
    if (_current!.color == const Color(0xFFFACC15)) return;

    final rotated = _current!.blocks.map((p) => Point(-p.y, p.x)).toList();
    if (_isValidPosition(rotated, _current!.origin)) {
      HapticFeedback.selectionClick();
      setState(() => _current!.blocks = rotated);
    }
  }

  void _moveDown() {
    if (!_isPlaying || _current == null) return;
    final nextOrigin = Point(_current!.origin.x, _current!.origin.y + 1);
    if (_isValidPosition(_current!.blocks, nextOrigin)) {
      setState(() => _current!.origin = nextOrigin);
    } else {
      _lockPiece();
    }
  }

  void _hardDrop() {
    if (!_isPlaying || _current == null) return;
    HapticFeedback.lightImpact();
    while (_isValidPosition(
      _current!.blocks,
      Point(_current!.origin.x, _current!.origin.y + 1),
    )) {
      _current!.origin = Point(_current!.origin.x, _current!.origin.y + 1);
      _score += 2;
    }
    if (_score > _bestScore) _bestScore = _score;
    _lockPiece();
    setState(() {});
  }

  void _lockPiece() {
    final p = _current!;
    for (final b in p.blocks) {
      final gx = p.origin.x + b.x;
      final gy = p.origin.y + b.y;
      if (gy >= 0 && gy < _rows && gx >= 0 && gx < _cols) {
        _board[gy][gx] = p.color;
      }
    }
    _clearFullLines();
    _spawnPiece();
  }

  void _clearFullLines() {
    int cleared = 0;
    for (int r = _rows - 1; r >= 0; r--) {
      if (_board[r].every((cell) => cell != null)) {
        _board.removeAt(r);
        _board.insert(0, List.filled(_cols, null));
        cleared++;
        r++;
      }
    }
    if (cleared > 0) {
      HapticFeedback.mediumImpact();
      const lineScores = [0, 100, 300, 500, 800];
      _score += lineScores[min(cleared, 4)];
      _lines += cleared;
      if (_score > _bestScore) _bestScore = _score;
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nextTpl = _templates[_nextTemplateIdx];

    return Scaffold(
      backgroundColor: const Color(0xFF070B14),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text(
          'Neon Block Drop',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        centerTitle: true,
        actions: [
          IconButton(onPressed: _initGame, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _statTile('SCORE', '$_score', const Color(0xFF38BDF8)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _statTile('LINES', '$_lines', const Color(0xFF10B981)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _statTile(
                    'BEST',
                    '$_bestScore',
                    const Color(0xFFFACC15),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 64,
                  height: 54,
                  decoration: BoxDecoration(
                    color: const Color(0xFF111827),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: CustomPaint(
                    painter: _NextPiecePainter(
                      blocks: nextTpl.$1,
                      color: nextTpl.$2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: _cols / _rows,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF0E1525),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white12, width: 2),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Stack(
                        children: [
                          CustomPaint(
                            painter: _BoardPainter(
                              board: _board,
                              current: _current,
                            ),
                            size: Size.infinite,
                          ),
                          if (_isGameOver)
                            Container(
                              color: Colors.black.withValues(alpha: 0.78),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'GAME OVER',
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFFF43F5E),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    FilledButton(
                                      onPressed: _initGame,
                                      child: const Text('PLAY AGAIN'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _ctrlBtn(Icons.arrow_back_rounded, () => _moveHorizontal(-1)),
                _ctrlBtn(Icons.rotate_right_rounded, _rotatePiece),
                _ctrlBtn(Icons.arrow_downward_rounded, _moveDown),
                _ctrlBtn(Icons.vertical_align_bottom_rounded, _hardDrop),
                _ctrlBtn(Icons.arrow_forward_rounded, () => _moveHorizontal(1)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _ctrlBtn(IconData icon, VoidCallback onTap) {
    return SizedBox(
      width: 56,
      height: 52,
      child: FilledButton.tonal(
        onPressed: _isPlaying ? onTap : null,
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Icon(icon, size: 26),
      ),
    );
  }

  Widget _statTile(String title, String val, Color color) {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 9.5,
              color: Colors.white54,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            val,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  final List<List<Color?>> board;
  final _Piece? current;

  _BoardPainter({required this.board, required this.current});

  @override
  void paint(Canvas canvas, Size size) {
    final rows = board.length;
    final cols = board[0].length;
    final cw = size.width / cols;
    final ch = size.height / rows;

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 0.8;
    for (int c = 1; c < cols; c++) {
      canvas.drawLine(
        Offset(c * cw, 0),
        Offset(c * cw, size.height),
        gridPaint,
      );
    }
    for (int r = 1; r < rows; r++) {
      canvas.drawLine(Offset(0, r * ch), Offset(size.width, r * ch), gridPaint);
    }

    void drawBlock(int gx, int gy, Color color) {
      if (gy < 0 || gy >= rows || gx < 0 || gx >= cols) return;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(gx * cw + 1.2, gy * ch + 1.2, cw - 2.4, ch - 2.4),
        const Radius.circular(4),
      );
      canvas.drawRRect(rect, Paint()..color = color);
    }

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final col = board[r][c];
        if (col != null) drawBlock(c, r, col);
      }
    }

    if (current != null) {
      for (final b in current!.blocks) {
        drawBlock(
          current!.origin.x + b.x,
          current!.origin.y + b.y,
          current!.color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) => true;
}

class _NextPiecePainter extends CustomPainter {
  final List<Point<int>> blocks;
  final Color color;

  _NextPiecePainter({required this.blocks, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 10.0;
    final cx = size.width / 2 - cell / 2;
    final cy = size.height / 2 - cell / 2;
    for (final b in blocks) {
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(cx + b.x * cell, cy + b.y * cell, cell - 1.5, cell - 1.5),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(rect, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _NextPiecePainter oldDelegate) => true;
}
