import 'package:flutter/material.dart';
import '../models/payroll_model.dart';
import '../models/user_model.dart';
import '../services/exchange_rate_service.dart';
import '../services/localization_service.dart';

class ProfileScreen extends StatelessWidget {
  final AppUser user;
  final SalaryConfig salaryConfig;
  final AppLanguage language;
  final bool isDarkMode;
  final ValueChanged<AppUser> onUpdateUser;
  final ValueChanged<SalaryConfig> onUpdateConfig;
  final ValueChanged<AppLanguage> onUpdateLanguage;
  final ValueChanged<bool> onToggleDarkMode;

  const ProfileScreen({
    super.key,
    required this.user,
    required this.salaryConfig,
    required this.language,
    required this.isDarkMode,
    required this.onUpdateUser,
    required this.onUpdateConfig,
    required this.onUpdateLanguage,
    required this.onToggleDarkMode,
  });

  String _tr(String key, [Map<String, String>? params]) =>
      LocalizationService.tr(language, key, params);

  void _showEditProfileDialog(BuildContext context) {
    final nameCtrl = TextEditingController(text: user.name);
    final emailCtrl = TextEditingController(text: user.email);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('កែប្រែព័ត៌មានគណនី'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'ឈ្មោះ (Full Name)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(labelText: 'អ៊ីមែល (Email)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_tr('btn_cancel')),
          ),
          FilledButton(
            onPressed: () {
              onUpdateUser(user.copyWith(
                name: nameCtrl.text.trim().isEmpty
                    ? user.name
                    : nameCtrl.text.trim(),
                email: emailCtrl.text.trim(),
              ));
              Navigator.pop(ctx);
            },
            child: Text(_tr('btn_save')),
          ),
        ],
      ),
    );
  }

  void _showLanguageDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('ជ្រើសរើសភាសា / Language / 언어 선택'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        children: AppLanguage.values
            .map((lang) => _buildLanguageOption(ctx, lang))
            .toList(),
      ),
    );
  }

  Widget _buildLanguageOption(BuildContext ctx, AppLanguage lang) {
    final selected = language == lang;
    return ListTile(
      leading: Text(lang.flag, style: const TextStyle(fontSize: 22)),
      title: Text(
        lang.label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
      trailing: selected
          ? const Icon(Icons.check_circle_rounded, color: Color(0xFF2563EB))
          : null,
      onTap: () {
        onUpdateLanguage(lang);
        Navigator.pop(ctx);
      },
    );
  }

  void _showExchangeRateDialog(BuildContext context) {
    final khrCtrl = TextEditingController(
        text: salaryConfig.krwToKhrRate.toStringAsFixed(2));
    final usdCtrl = TextEditingController(
        text: salaryConfig.krwToUsdRate.toStringAsFixed(5));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(_tr('live_rate_title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: khrCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: '1 វ៉ុន (KRW ₩) ទៅ រៀលខ្មែរ (KHR ៛)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: usdCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: '1 វ៉ុន (KRW ₩) ទៅ ដុល្លារ (USD \$)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_tr('btn_cancel')),
          ),
          FilledButton(
            onPressed: () async {
              final khr = double.tryParse(khrCtrl.text) ?? 3.00;
              final usd = double.tryParse(usdCtrl.text) ?? 0.00074;
              await ExchangeRateService.saveManualRates(khr, usd);
              onUpdateConfig(
                salaryConfig.copyWith(krwToKhrRate: khr, krwToUsdRate: usd),
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(_tr('btn_save')),
          ),
        ],
      ),
    );
  }

  void _showPayCycleDialog(BuildContext context) {
    int currentPayDay = salaryConfig.payDay;
    bool isAutoStart = salaryConfig.cycleStartDay == null;
    int currentStartDay = salaryConfig.effectiveCycleStartDay;
    bool useCycle = salaryConfig.usePayCycle;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final autoResetDay = currentPayDay >= 31 ? 1 : currentPayDay + 1;
          final effectiveStart = isAutoStart ? autoResetDay : currentStartDay;

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Row(
              children: [
                const Icon(Icons.calendar_month_rounded, color: Color(0xFF2563EB)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _tr('dialog_pay_cycle_title'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      _tr('enable_pay_cycle'),
                      style:
                          const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      _tr('enable_pay_cycle_desc'),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    value: useCycle,
                    onChanged: (val) {
                      setDialogState(() => useCycle = val);
                    },
                  ),
                  const Divider(height: 18),
                  Text(
                    _tr('payday_select_label'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<int>(
                    initialValue: currentPayDay,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.monetization_on_rounded,
                          color: Color(0xFFF59E0B)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: List.generate(31, (i) => i + 1)
                        .map((d) => DropdownMenuItem(
                              value: d,
                              child: Text(
                                '${_tr('day_prefix')} $d${_tr('day_suffix')}${d == 10 ? ' (EPS Korea 🇰🇷)' : (d == 1 ? ' (1st)' : (d == 25 ? ' (25th)' : ''))}',
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          currentPayDay = val;
                          if (isAutoStart) {
                            currentStartDay = val >= 31 ? 1 : val + 1;
                          }
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _tr('cycle_start_select_label'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  RadioListTile<bool>(
                    contentPadding: EdgeInsets.zero,
                    value: true,
                    groupValue: isAutoStart,
                    title: Text(
                      _tr('auto_day_after_payday', {'day': autoResetDay.toString()}),
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      _tr('auto_day_after_desc'),
                      style: const TextStyle(fontSize: 11),
                    ),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          isAutoStart = true;
                          currentStartDay = autoResetDay;
                        });
                      }
                    },
                  ),
                  RadioListTile<bool>(
                    contentPadding: EdgeInsets.zero,
                    value: false,
                    groupValue: isAutoStart,
                    title: Text(
                      _tr('custom_start_day'),
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => isAutoStart = false);
                      }
                    },
                  ),
                  if (!isAutoStart) ...[
                    const SizedBox(height: 4),
                    DropdownButtonFormField<int>(
                      initialValue: currentStartDay,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.play_circle_fill_rounded,
                            color: Color(0xFF10B981)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: List.generate(31, (i) => i + 1)
                          .map((d) => DropdownMenuItem(
                                value: d,
                                child: Text('${_tr('day_prefix')} $d${_tr('day_suffix')}'),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => currentStartDay = val);
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: 14),
                  // Visual Preview Box
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.info_outline_rounded,
                                size: 16, color: Color(0xFF2563EB)),
                            const SizedBox(width: 6),
                            Text(
                              _tr('cycle_preview_title'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF1D4ED8),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_tr('cycle_preview_start')} $effectiveStart\n'
                          '${_tr('cycle_preview_pay')} $currentPayDay\n'
                          '${_tr('cycle_preview_next')}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            height: 1.45,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(_tr('btn_cancel')),
              ),
              FilledButton(
                onPressed: () {
                  final newCfg = salaryConfig.copyWith(
                    payDay: currentPayDay,
                    cycleStartDay: isAutoStart ? null : currentStartDay,
                    usePayCycle: useCycle,
                  );
                  onUpdateConfig(newCfg);
                  Navigator.pop(ctx);
                },
                child: Text(_tr('btn_save')),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tenK = (salaryConfig.krwToKhrRate * 10000).round();

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
          children: [
            Text(
              _tr('tab_profile'),
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 14),
            // User Profile Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white38, width: 1.5),
                      image: const DecorationImage(
                        image: AssetImage('assets/images/logo.jpg'),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          user.email,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Full Release • គ្មានផ្ទាំងពាណិជ្ជកម្ម (No Ads)',
                            style: TextStyle(
                              color: Color(0xFFFDE68A),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _showEditProfileDialog(context),
                    icon: const Icon(Icons.edit_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Settings Card
            Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.language_rounded,
                        color: Color(0xFF2563EB)),
                    title: Text(
                      _tr('language_setting'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${language.flag} ${language.label}'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _showLanguageDialog(context),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.currency_exchange_rounded,
                        color: Color(0xFF059669)),
                    title: const Text(
                      'ហាងឆេង និងអត្រាប្តូរប្រាក់ (Exchange Rate)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '1 ₩ = ${salaryConfig.krwToKhrRate.toStringAsFixed(2)} ៛ (1 ម៉ឺនវ៉ុន = $tenK ៛)',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _showExchangeRateDialog(context),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.calendar_month_rounded,
                        color: Color(0xFFF59E0B)),
                    title: Text(
                      _tr('dialog_pay_cycle_title'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      salaryConfig.usePayCycle
                          ? '${_tr('payday_label')} ${salaryConfig.payDay} (${_tr('cycle_reset_note')} ${salaryConfig.effectiveCycleStartDay})'
                          : _tr('calendar_month_title'),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _showPayCycleDialog(context),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.dark_mode_rounded,
                        color: Color(0xFF7C3AED)),
                    title: const Text(
                      'រូបរាងងងឹត (Dark Theme)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text(
                        'ការពារភ្នែកនៅពេលប្រើប្រាស់ពេលយប់'),
                    value: isDarkMode,
                    onChanged: onToggleDarkMode,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // App Info Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.verified_user_rounded,
                          color: Color(0xFF059669), size: 20),
                      SizedBox(width: 8),
                      Text(
                        'អំពី Khmer Salary (ប្រាក់ខែខ្មែរ)',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text(
                    '• គណនាប្រាក់ខែ និងម៉ោងធ្វើការដល់កម្រិតនាទីតាមស្តង់ដារក្រសួងការងារកូរ៉េ (MOEL 1.5x)\n'
                    '• គាំទ្រប្រតិទិនម៉ោងការងារ វិក្កយបត្រប្រាក់ខែផ្លូវការ (한국어/ខ្មែរ) និងហាងឆេងផ្ទាល់ (KRW/KHR/USD)\n'
                    '• ទិន្នន័យត្រូវបានរក្សាទុកលើឧបករណ៍ដោយសុវត្ថិភាព (Offline & Online)',
                    style: TextStyle(fontSize: 12, height: 1.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
