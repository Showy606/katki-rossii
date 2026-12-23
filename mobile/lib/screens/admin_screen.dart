import 'package:material_ui/material_ui.dart';

import '../config/api_config.dart';
import '../models/rink_models.dart';
import '../services/api_service.dart';
import '../theme/winter_theme.dart';

class AdminScreen extends StatefulWidget {
  final ApiService api;

  const AdminScreen({super.key, required this.api});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _passwordCtrl = TextEditingController();
  bool _loading = false;
  List<RinkDetail> _pending = [];

  @override
  void initState() {
    super.initState();
    if (widget.api.isAdminAuthorized) {
      _loadPending();
    }
  }

  @override
  void dispose() {
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final pwd = _passwordCtrl.text.trim();
    if (pwd.isEmpty) return;

    setState(() => _loading = true);
    try {
      await widget.api.adminLogin(pwd);
      _passwordCtrl.clear();
      await _loadPending();
    } catch (e) {
      _showSnack('Ошибка входа: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadPending() async {
    setState(() => _loading = true);
    try {
      final list = await widget.api.getPendingRinks();
      if (mounted) setState(() => _pending = list);
    } catch (e) {
      _showSnack('Не удалось загрузить заявки: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _moderate(int rinkId, bool approve) async {
    try {
      if (approve) {
        await widget.api.approveRink(rinkId);
      } else {
        await widget.api.rejectRink(rinkId);
      }
      setState(() => _pending.removeWhere((r) => r.id == rinkId));
      _showSnack(approve ? 'Каток одобрен и добавлен на карту' : 'Заявка отклонена');
    } catch (e) {
      _showSnack('Ошибка модерации: $e');
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final p = WinterPalette.of(context);

    return Scaffold(
      backgroundColor: p.scaffoldBg,
      appBar: AppBar(
        backgroundColor: p.scaffoldBg,
        foregroundColor: p.textPrimary,
        elevation: 0,
        title: const Text(
          'МОДЕРАЦИЯ',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.4,
          ),
        ),
        actions: [
          if (widget.api.isAdminAuthorized) ...[
            IconButton(
              tooltip: 'Обновить',
              onPressed: _loadPending,
              icon: const Icon(Icons.refresh_rounded),
            ),
            IconButton(
              tooltip: 'Выйти',
              onPressed: () {
                widget.api.logoutAdmin();
                setState(() => _pending.clear());
              },
              icon: const Icon(Icons.logout_rounded),
            ),
          ],
        ],
      ),
      body: widget.api.isAdminAuthorized
          ? _buildPendingList(p)
          : _buildLoginCard(p),
    );
  }

  Widget _buildLoginCard(WinterPalette p) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: p.cardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: p.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.shield_outlined, color: p.accent),
                  const SizedBox(width: 10),
                  Text(
                    'Вход модератора',
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Доступ к /api/admin/* защищён Bearer-токеном.',
                style: TextStyle(color: p.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordCtrl,
                obscureText: true,
                style: TextStyle(color: p.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Пароль администратора',
                  labelStyle: TextStyle(color: p.textSecondary),
                  filled: true,
                  fillColor: p.inputBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: p.border),
                  ),
                ),
                onSubmitted: (_) => _login(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _loading ? null : _login,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: p.isDark
                        ? WinterColors.warmGold
                        : WinterColors.inkDark,
                    foregroundColor:
                        p.isDark ? WinterColors.inkDark : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(
                          'ВОЙТИ',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.5,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPendingList(WinterPalette p) {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: p.accent));
    }
    if (_pending.isEmpty) {
      return Center(
        child: Text(
          'Новых заявок на модерацию нет',
          style: TextStyle(color: p.textSecondary, fontSize: 15),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      itemCount: _pending.length,
      itemBuilder: (_, idx) {
        final rink = _pending[idx];
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.cardBg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                rink.name,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${rink.address} · ${iceTypeShortLabel(rink.iceType)}',
                style: TextStyle(color: p.textSecondary, fontSize: 13),
              ),
              if (rink.description != null && rink.description!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  rink.description!,
                  style: TextStyle(color: p.textPrimary, fontSize: 13),
                ),
              ],
              if (rink.photos.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 76,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: rink.photos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        ApiConfig.resolveMediaUrl(rink.photos[i].url),
                        width: 96,
                        height: 76,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _moderate(rink.id, false),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('Отклонить'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFE05A5A),
                        side: const BorderSide(color: Color(0xFFE05A5A)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _moderate(rink.id, true),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Одобрить'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E7D32),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}