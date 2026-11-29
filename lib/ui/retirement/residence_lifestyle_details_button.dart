import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spend_trends/domain/retirement/residence_lifestyle.dart';
import 'package:url_launcher/link.dart';

/// Opens how the location presets are estimated, for the preset the
/// lifestyle sits on (or all of them when it is a custom percent).
class const ResidenceLifestyleDetailsButton({
  required final ResidenceLifestyle lifestyle,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ResidenceLifestylePreset? preset =
        lifestyle.preset ??
        (lifestyle.percent == ResidenceLifestylePreset.currentLifestyle.percent
            ? ResidenceLifestylePreset.currentLifestyle
            : null);
    return IconButton(
      onPressed: () => _showPresetDetails(context, preset),
      tooltip: 'How location presets are estimated',
      icon: const Icon(Icons.info_outline, size: 16),
      color: EColors.textMuted,
      style: IconButton.styleFrom(
        minimumSize: const Size(28, 32),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  Future<void> _showPresetDetails(
    BuildContext context,
    ResidenceLifestylePreset? preset,
  ) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      backgroundColor: EColors.surfaceInset,
      title: Text(preset?.label ?? 'Location presets', style: EText.section),
      content: _presetDetails(preset),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  Widget _presetDetails(ResidenceLifestylePreset? preset) => SizedBox(
    width: 440,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: ELayout.spaceMd,
      children: [
        Text(
          'Each preset scales your base non-housing budget in today’s dollars '
          'for the years you live there. The base comes from your last 365 '
          'days of spending or the override in Assumptions. Set rent or '
          'purchase costs in the housing controls. The projection uses its '
          'U.S. tax and health coverage assumptions for every preset.',
          style: EText.body.small,
        ),
        if (preset == ResidenceLifestylePreset.singapore)
          Text(
            'Singapore at 120% is the high-spending scenario. The 2023 '
            'national household price comparison is about 80% of the U.S. '
            'level. This scenario budgets extra for choices like frequent '
            'international travel, premium dining, or owning a car.',
            style: EText.body.small,
          ),
        if (preset == null ||
            preset == ResidenceLifestylePreset.vietnam ||
            preset == ResidenceLifestylePreset.taiwan)
          Text(
            'Vietnam and Taiwan use 2023 national household price data. '
            'The estimate adjusts 60% of the budget to local prices and '
            'keeps 40% at your base spending level for costs that may not '
            'fall after a move. The results are rounded to five points.',
            style: EText.body.small,
          ),
        if (preset == null || _isUsMetro(preset))
          Text(
            'U.S. presets average the 2024 metro price indexes for goods '
            'and other services, excluding the separate rent index. They '
            'use the U.S. average as a reference for your current budget.',
            style: EText.body.small,
          ),
        ..._benchmarkSources(preset),
      ],
    ),
  );

  List<Widget> _benchmarkSources(ResidenceLifestylePreset? preset) {
    final Widget metroData = _source(
      'BEA · Metro price data',
      'https://fred.stlouisfed.org/release/tables?eid=233895&rid=403',
    );
    final Widget usHouseholdPrices = _source(
      'Penn World Table · United States',
      'https://fred.stlouisfed.org/series/PLCCPPUSA670NRUG',
    );
    return switch (preset) {
      ResidenceLifestylePreset.currentLifestyle => const [],
      ResidenceLifestylePreset.vietnam => [
        _source(
          'Penn World Table · Vietnam',
          'https://fred.stlouisfed.org/series/PLCCPPVNA670NRUG',
        ),
        usHouseholdPrices,
      ],
      ResidenceLifestylePreset.taiwan => [
        _source(
          'Penn World Table · Taiwan',
          'https://fred.stlouisfed.org/series/PLCCPPTWA670NRUG',
        ),
        usHouseholdPrices,
      ],
      ResidenceLifestylePreset.singapore => [
        _source(
          'Penn World Table · Singapore',
          'https://fred.stlouisfed.org/series/PLCCPPSGA670NRUG',
        ),
        usHouseholdPrices,
      ],
      null => [
        metroData,
        _source(
          'Penn World Table · Household prices',
          'https://www.rug.nl/ggdc/productivity/pwt/?lang=en',
        ),
      ],
      _ => [metroData],
    };
  }

  bool _isUsMetro(ResidenceLifestylePreset preset) => switch (preset) {
    ResidenceLifestylePreset.austin ||
    ResidenceLifestylePreset.boston ||
    ResidenceLifestylePreset.sanDiego ||
    ResidenceLifestylePreset.newYork => true,
    _ => false,
  };

  Widget _source(String label, String url) => Link(
    uri: Uri.parse(url),
    target: LinkTarget.blank,
    builder: (context, followLink) => TextButton.icon(
      onPressed: followLink,
      icon: const Icon(Icons.open_in_new, size: 14),
      label: Text(label, textAlign: TextAlign.start),
    ),
  );
}
