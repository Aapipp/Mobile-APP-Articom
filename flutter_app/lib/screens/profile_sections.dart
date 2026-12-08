import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../auth/clerk_account.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/articomm_design.dart';
import '../core/widgets/articomm_logo.dart';

String initialsOf(String name, {int max = 2, String fallback = 'AR'}) {
  final value = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(max)
      .map((part) => String.fromCharCode(part.runes.first).toUpperCase())
      .join();
  return value.isEmpty ? fallback : value;
}

/// Circular avatar that shows [image] when available and initials otherwise.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({
    super.key,
    required this.name,
    required this.radius,
    this.image,
  });

  final String name;
  final double radius;
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    final initials = Text(
      initialsOf(name),
      style: TextStyle(
        fontSize: radius * 0.62,
        fontWeight: FontWeight.w700,
        color: AppColors.primary,
      ),
    );
    return Container(
      width: radius * 2,
      height: radius * 2,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primaryFixed,
      ),
      foregroundDecoration: image == null
          ? null
          : const BoxDecoration(
              shape: BoxShape.circle,
              border: Border.fromBorderSide(
                BorderSide(color: AppColors.outlineVariant),
              ),
            ),
      child: image == null
          ? initials
          : Image(
              image: image!,
              width: radius * 2,
              height: radius * 2,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              isAntiAlias: true,
              errorBuilder: (_, __, ___) => initials,
              frameBuilder: (_, child, frame, sync) =>
                  sync || frame != null ? child : initials,
            ),
    );
  }
}

/// Clerk account details: photo, name, email, settings, and sign-out.
class AccountCard extends StatelessWidget {
  const AccountCard({
    super.key,
    required this.account,
    required this.signingOut,
    required this.onSignOut,
  });

  final ClerkAccount account;
  final bool signingOut;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final imageUrl = account.imageUrl;
    final settings = account.openSettings;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InitialsAvatar(
                name: account.name,
                radius: 30,
                image: imageUrl == null || imageUrl.isEmpty
                    ? null
                    : NetworkImage(imageUrl),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(account.name, style: theme.titleMedium),
                    if (account.email.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(account.email, style: theme.bodySmall),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (settings != null)
                OutlinedButton.icon(
                  onPressed: () => settings(context),
                  icon: const Icon(Icons.manage_accounts_outlined, size: 18),
                  label: const Text('Account Settings'),
                ),
              OutlinedButton.icon(
                onPressed: signingOut ? null : onSignOut,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                ),
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Sign Out of Workspace'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class TeamMember {
  const TeamMember(this.name, this.nim, this.photoAsset);

  final String name;
  final String nim;
  final String photoAsset;
}

const developmentTeamClass = 'BM-5A';
const developmentTeam = [
  TeamMember(
      'Adlin Naufal Hakim', '2403421037', 'assets/team/adlin_naufal.jpg'),
  TeamMember(
      'Ahmad Afif Prasetiyo', '2403421004', 'assets/team/ahmad_afif.jpg'),
  TeamMember('Muhammad Hisyam Dzakhwan', '2403421034',
      'assets/team/muhammad_hisyam.jpg'),
];

/// Lists the team with optional photos. Missing photo files fall back to
/// initials, so the app builds and runs without them.
class DevelopmentTeamCard extends StatefulWidget {
  const DevelopmentTeamCard({super.key, this.bundle});

  final AssetBundle? bundle;

  @override
  State<DevelopmentTeamCard> createState() => _DevelopmentTeamCardState();
}

class _DevelopmentTeamCardState extends State<DevelopmentTeamCard> {
  late final Future<Set<String>> _assets = _loadAssets();

  Future<Set<String>> _loadAssets() async {
    try {
      final manifest =
          await AssetManifest.loadFromAssetBundle(widget.bundle ?? rootBundle);
      return manifest.listAssets().toSet();
    } catch (_) {
      return const {};
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Development Team', style: theme.titleMedium),
              ),
              const StatusBadge(
                label: 'Class $developmentTeamClass',
                tone: BadgeTone.primary,
              ),
            ],
          ),
          const SizedBox(height: 16),
          FutureBuilder<Set<String>>(
            future: _assets,
            builder: (context, snapshot) {
              final available = snapshot.data ?? const <String>{};
              return Column(
                children: [
                  for (var i = 0; i < developmentTeam.length; i++) ...[
                    if (i > 0) const SizedBox(height: 14),
                    _TeamMemberRow(
                      member: developmentTeam[i],
                      hasPhoto:
                          available.contains(developmentTeam[i].photoAsset),
                      bundle: widget.bundle,
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TeamMemberRow extends StatelessWidget {
  const _TeamMemberRow({
    required this.member,
    required this.hasPhoto,
    this.bundle,
  });

  final TeamMember member;
  final bool hasPhoto;
  final AssetBundle? bundle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Row(
      children: [
        InitialsAvatar(
          name: member.name,
          radius: 28,
          image:
              hasPhoto ? AssetImage(member.photoAsset, bundle: bundle) : null,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(member.name, style: theme.titleSmall),
              const SizedBox(height: 2),
              Text(member.nim, style: AppTheme.monoStyle(fontSize: 12.5)),
            ],
          ),
        ),
      ],
    );
  }
}

/// App identity, build version, description, and institution.
class AboutCard extends StatelessWidget {
  const AboutCard({super.key, this.versionLoader});

  /// Overridable for tests; defaults to the platform build information.
  final Future<PackageInfo> Function()? versionLoader;

  static const description =
      'Articomm is an AI-powered academic research assistant that simplifies '
      'scientific paper analysis through Natural Language Processing, '
      'automated summarization, topic classification, and semantic article '
      'recommendations.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ArticommLogo(size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Articomm', style: theme.titleMedium),
                    const SizedBox(height: 2),
                    Text('AI-Powered Academic Research Assistant',
                        style: theme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FutureBuilder<PackageInfo>(
            future: (versionLoader ?? PackageInfo.fromPlatform)(),
            builder: (context, snapshot) {
              final info = snapshot.data;
              final label = info == null
                  ? 'Version —'
                  : info.buildNumber.isEmpty
                      ? 'Version ${info.version}'
                      : 'Version ${info.version} (build ${info.buildNumber})';
              return StatusBadge(label: label, tone: BadgeTone.neutral);
            },
          ),
          const SizedBox(height: 14),
          Text(description, style: theme.bodyMedium),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),
          const _InstitutionLine(
              icon: Icons.account_balance_outlined,
              text: 'Politeknik Negeri Jakarta'),
          const SizedBox(height: 8),
          const _InstitutionLine(
              icon: Icons.electrical_services_outlined,
              text: 'Jurusan Teknik Elektro'),
          const SizedBox(height: 8),
          const _InstitutionLine(
              icon: Icons.school_outlined,
              text: 'Program Studi Broadband Multimedia'),
          const SizedBox(height: 16),
          Text('Copyright © 2026 Articomm', style: theme.bodySmall),
        ],
      ),
    );
  }
}

class _InstitutionLine extends StatelessWidget {
  const _InstitutionLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}
