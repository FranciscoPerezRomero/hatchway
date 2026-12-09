import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// Emojis de un solo codepoint (sin selector de variación ni tono de piel)
/// para elegir sin arriesgarse al problema de `sanitizarEmoji`.
const emojisSugeridos = [
  '★', '☕', '🍕', '🍰', '🧁', '🍪', '🍩', '🥐', '🍦', '🧋', '🍔', '🌮',
  '🍫', '🎂', '🎁', '🎉', '🔥', '🌟', '💎', '🏆', '👑', '🌸', '🐾', '✂',
];

/// Sellify rechaza el icono (o lo cuenta distinto) si trae caracteres
/// invisibles que algunos lugares agregan al copiar un emoji: el selector de
/// variación (U+FE0F/FE0E), el ZWJ que une varios emoji en uno (U+200D) y los
/// modificadores de tono de piel (U+1F3FB–1F3FF). Esto los quita y recorta a
/// 8 codepoints — el límite real de Sellify — sin tocar texto normal.
String sanitizarEmoji(String input) {
  final sinInvisibles = input.replaceAll('️', '').replaceAll('︎', '').replaceAll('‍', '');
  final runas = sinInvisibles.runes.where((r) => r < 0x1F3FB || r > 0x1F3FF).take(8).toList();
  return String.fromCharCodes(runas);
}

/// Campo para el emoji/ícono del negocio (tema o sello personalizado): deja
/// elegir de una lista ya probada, o pegar uno a mano (limpiado al vuelo con
/// `sanitizarEmoji`) — ver el error de registro por emojis con formato raro.
class EmojiIconField extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onChanged;

  const EmojiIconField({super.key, required this.controller, required this.onChanged});

  void _elegir(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surfaceBlock,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero, side: BorderSide(color: AppColors.neonRed, width: 1.5)),
        title: Text('ELEGIR ÍCONO', style: AppTypography.mono(fontSize: 14, fontWeight: FontWeight.w700)),
        content: SizedBox(
          width: 320,
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final e in emojisSugeridos)
                InkWell(
                  onTap: () {
                    controller.text = e;
                    onChanged();
                    Navigator.of(dialogContext).pop();
                  },
                  child: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(border: Border.all(color: AppColors.borderDim)),
                    child: Text(e, style: const TextStyle(fontSize: 20)),
                  ),
                ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('CERRAR'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(border: Border.all(color: AppColors.borderDim)),
              child: Text(controller.text.trim().isEmpty ? '—' : controller.text.trim(), style: const TextStyle(fontSize: 20)),
            ),
            const SizedBox(width: AppSpacing.sm),
            OutlinedButton(onPressed: () => _elegir(context), child: const Text('ELEGIR')),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: TextFormField(
                controller: controller,
                style: AppTypography.sans(fontSize: 13),
                decoration: const InputDecoration(hintText: 'o pega uno aquí'),
                onChanged: (v) {
                  final limpio = sanitizarEmoji(v);
                  if (limpio != v) {
                    controller.value = TextEditingValue(text: limpio, selection: TextSelection.collapsed(offset: limpio.length));
                  }
                  onChanged();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text('Si pegaste uno y dio error al registrar, usa ELEGIR — evita el problema de formato.', style: AppTypography.mono(fontSize: 10, color: AppColors.textMuted)),
      ],
    );
  }
}
