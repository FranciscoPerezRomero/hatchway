import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_shell.dart';

class SidebarNav extends StatelessWidget {
  final AppSection currentSection;
  final ValueChanged<AppSection> onSectionChanged;

  const SidebarNav({super.key, required this.currentSection, required this.onSectionChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 256,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xxl),
      decoration: const BoxDecoration(
        color: AppColors.bgPanel,
        border: Border(right: BorderSide(color: AppColors.borderDim, width: 1.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                color: AppColors.neonRed,
                child: const Icon(Icons.layers_outlined, color: Colors.black, size: 16),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'HATCHWAY',
                style: AppTypography.mono(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary, letterSpacing: 1.5),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxxl),
          _navItem('PROYECTOS', Icons.dashboard_outlined, selected: currentSection == AppSection.proyectos, onTap: () => onSectionChanged(AppSection.proyectos)),
          const SizedBox(height: AppSpacing.xs),
          _navItem('BLOG', Icons.article_outlined, selected: currentSection == AppSection.blog, onTap: () => onSectionChanged(AppSection.blog)),
          const SizedBox(height: AppSpacing.xs),
          _navItem('COTIZACIONES', Icons.request_quote_outlined, selected: currentSection == AppSection.cotizaciones, onTap: () => onSectionChanged(AppSection.cotizaciones)),
          const SizedBox(height: AppSpacing.xs),
          _navItem('CLIENTES', Icons.people_outline, selected: currentSection == AppSection.clientes, onTap: () => onSectionChanged(AppSection.clientes)),
          const SizedBox(height: AppSpacing.xs),
          _navItem('SELLOS', Icons.qr_code_2_outlined, selected: currentSection == AppSection.sellos, onTap: () => onSectionChanged(AppSection.sellos)),
          const SizedBox(height: AppSpacing.xs),
          _navItem('REPORTES', Icons.bar_chart_outlined, selected: currentSection == AppSection.reportes, onTap: () => onSectionChanged(AppSection.reportes)),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _navItem(String label, IconData icon, {required bool selected, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: selected ? const Color(0x1FFF2340) : Colors.transparent,
          border: Border(left: BorderSide(color: selected ? AppColors.neonRed : Colors.transparent, width: 3)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: selected ? AppColors.neonRed : AppColors.textSecondary),
            const SizedBox(width: AppSpacing.sm),
            Text(label, style: AppTypography.mono(fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? AppColors.neonRed : AppColors.textSecondary, letterSpacing: 1)),
          ],
        ),
      ),
    );
  }
}
