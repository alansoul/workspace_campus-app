// ============================================================================
// northstar_web_nav.dart
// Purpose: Defines the navigation data models and role-aware sidebar builder
//   for the desktop/web layout of the Northstar freelance workspace.
// Role in app: Consumed by the freelance hub's wide-screen sidebar navigation
//   to mirror the web app's grouped menu structure across Marketplace,
//   Client, Agency, Admin, and Freelancer modes.
// ============================================================================

import 'package:flutter/material.dart';
import '../../data/services/freelance_service.dart';

/// Represents a single clickable entry in the wide-screen Northstar sidebar.
class NorthstarSidebarItem {
  /// Creates a `NorthstarSidebarItem` describing a target tab and optional sub-route flags.
  const NorthstarSidebarItem({
    required this.id,
    required this.label,
    required this.icon,
    this.badge,
    this.tab = 0,
    this.v2SubTab,
    this.walletSubTab,
    this.savedOnly,
    this.isMessages = false,
    this.isPostProject = false,
    this.isMarketplaceView = false,
  });

  /// Unique identifier used to track the active/selected sidebar item.
  final String id;

  /// Display text shown beside `icon` in the sidebar.
  final String label;

  /// Leading icon rendered for this navigation item.
  final IconData icon;

  /// Optional pill badge text (for example live counts or `'3-TIER'`).
  final String? badge;

  /// Primary tab index in the freelance hub scaffold.
  final int tab;

  /// Optional sub-tab index when routing into the v2 Services/Studio view (`tab == 9`).
  final int? v2SubTab;

  /// Optional sub-tab index when routing into the Wallet & Billing view (`tab == 3`).
  final int? walletSubTab;

  /// Optional filter flag forwarded to job/saved-item views (`true` = saved only).
  final bool? savedOnly;

  /// Whether selecting this item should focus the contract messages/workroom view.
  final bool isMessages;

  /// Whether selecting this item should open the "Post a Project" modal/flow.
  final bool isPostProject;

  /// Whether this item belongs to the public Marketplace Discovery view.
  final bool isMarketplaceView;
}

/// Groups related `NorthstarSidebarItem` entries under an uppercase section `heading`.
class NorthstarSidebarGroup {
  /// Creates a `NorthstarSidebarGroup` with a section `heading` and `items` list.
  const NorthstarSidebarGroup({
    required this.heading,
    required this.items,
  });

  /// Section title displayed above the group's items.
  final String heading;

  /// Ordered navigation entries belonging to this section.
  final List<NorthstarSidebarItem> items;
}

/// Builds the sidebar navigation groups for the current workspace mode.
///
/// When `isMarketplaceView` is `true`, returns the public Marketplace Discovery
/// menu regardless of role; otherwise switches on `service.activeWorkspaceMode`
/// (`CLIENT`, `AGENCY`, `ADMIN`, or the default Freelancer workspace).
List<NorthstarSidebarGroup> buildWebParitySidebarGroups({
  required FreelanceService service,
  required bool isMarketplaceView,
  required bool isAdmin,
}) {
  // Public marketplace browsing view overrides role-specific workspace menus.
  if (isMarketplaceView) {
    return [
      NorthstarSidebarGroup(
        heading: 'MARKETPLACE DISCOVERY',
        items: [
          const NorthstarSidebarItem(
            id: 'mkt_explore',
            label: 'Explore',
            icon: Icons.auto_awesome_outlined,
            tab: 2,
            isMarketplaceView: true,
          ),
          const NorthstarSidebarItem(
            id: 'mkt_services',
            label: 'Browse Services',
            icon: Icons.storefront_outlined,
            badge: '3-TIER',
            tab: 9,
            v2SubTab: 0,
            isMarketplaceView: true,
          ),
          const NorthstarSidebarItem(
            id: 'mkt_talent',
            label: 'Find Talent',
            icon: Icons.people_outline_rounded,
            tab: 5,
            isMarketplaceView: true,
          ),
          const NorthstarSidebarItem(
            id: 'mkt_jobs',
            label: 'Browse Jobs',
            icon: Icons.explore_outlined,
            tab: 2,
            savedOnly: false,
            isMarketplaceView: true,
          ),
          const NorthstarSidebarItem(
            id: 'mkt_categories',
            label: 'Categories',
            icon: Icons.grid_view_rounded,
            tab: 2,
            isMarketplaceView: true,
          ),
          NorthstarSidebarItem(
            id: 'mkt_saved',
            label: 'Saved Items',
            icon: Icons.bookmark_border_rounded,
            // Show live saved-job count badge only when at least one job is saved.
            badge: service.savedJobIds.isNotEmpty
                ? '${service.savedJobIds.length}'
                : null,
            tab: 2,
            savedOnly: true,
            isMarketplaceView: true,
          ),
        ],
      ),
    ];
  }

  // Build role-specific sidebar sections based on the active workspace persona.
  switch (service.activeWorkspaceMode) {
    // Client mode: hiring, managing posted briefs, purchases, contracts, and billing.
    case 'CLIENT':
      return [
        const NorthstarSidebarGroup(
          heading: 'OVERVIEW',
          items: [
            NorthstarSidebarItem(
              id: 'cli_dashboard',
              label: 'Dashboard',
              icon: Icons.layers_outlined,
              tab: 4,
            ),
            NorthstarSidebarItem(
              id: 'cli_alerts',
              label: 'Activity & Alerts',
              icon: Icons.notifications_none_rounded,
              tab: 4,
            ),
          ],
        ),
        const NorthstarSidebarGroup(
          heading: 'HIRE TALENT',
          items: [
            NorthstarSidebarItem(
              id: 'cli_services',
              label: 'Browse Services',
              icon: Icons.storefront_outlined,
              tab: 9,
              v2SubTab: 0,
            ),
            NorthstarSidebarItem(
              id: 'cli_talent',
              label: 'Find Freelancers',
              icon: Icons.search_rounded,
              tab: 5,
            ),
            NorthstarSidebarItem(
              id: 'cli_saved_talent',
              label: 'Saved Talent',
              icon: Icons.people_outline_rounded,
              tab: 5,
            ),
          ],
        ),
        NorthstarSidebarGroup(
          heading: 'PROJECT MANAGEMENT',
          items: [
            const NorthstarSidebarItem(
              id: 'cli_post_project',
              label: 'Post a Project',
              icon: Icons.add_circle_outline_rounded,
              tab: 4,
              isPostProject: true,
            ),
            NorthstarSidebarItem(
              id: 'cli_job_posts',
              label: 'My Job Posts',
              icon: Icons.work_outline_rounded,
              badge:
                  service.myJobs.isNotEmpty ? '${service.myJobs.length}' : null,
              tab: 4,
            ),
            const NorthstarSidebarItem(
              id: 'cli_applicants',
              label: 'Applicants',
              icon: Icons.assignment_ind_outlined,
              tab: 4,
            ),
          ],
        ),
        const NorthstarSidebarGroup(
          heading: 'PURCHASES',
          items: [
            NorthstarSidebarItem(
              id: 'cli_orders',
              label: 'Service Orders',
              icon: Icons.shopping_bag_outlined,
              tab: 9,
              v2SubTab: 1,
            ),
            NorthstarSidebarItem(
              id: 'cli_offers',
              label: 'Custom Offers',
              icon: Icons.mail_outline_rounded,
              tab: 9,
              v2SubTab: 2,
            ),
            NorthstarSidebarItem(
              id: 'cli_consultations',
              label: 'Consultations & Retainers',
              icon: Icons.videocam_outlined,
              tab: 9,
              v2SubTab: 2,
            ),
          ],
        ),
        const NorthstarSidebarGroup(
          heading: 'CONTRACT MANAGEMENT',
          items: [
            NorthstarSidebarItem(
              id: 'cli_contracts',
              label: 'Active Contracts',
              icon: Icons.check_circle_outline_rounded,
              tab: 1,
            ),
            NorthstarSidebarItem(
              id: 'cli_tasks',
              label: 'Projects & Tasks',
              icon: Icons.folder_outlined,
              tab: 1,
            ),
            NorthstarSidebarItem(
              id: 'cli_milestones',
              label: 'Milestones & Escrow',
              icon: Icons.shield_outlined,
              tab: 1,
            ),
          ],
        ),
        const NorthstarSidebarGroup(
          heading: 'COMMUNICATION',
          items: [
            NorthstarSidebarItem(
              id: 'cli_messages',
              label: 'Messages',
              icon: Icons.chat_bubble_outline_rounded,
              tab: 1,
              isMessages: true,
            ),
          ],
        ),
        const NorthstarSidebarGroup(
          heading: 'FINANCE & TOOLS',
          items: [
            NorthstarSidebarItem(
              id: 'cli_billing',
              label: 'Billing & Invoices',
              icon: Icons.credit_card_outlined,
              tab: 3,
              walletSubTab: 1,
            ),
            NorthstarSidebarItem(
              id: 'cli_reviews',
              label: 'Reviews',
              icon: Icons.star_outline_rounded,
              tab: 7,
            ),
            NorthstarSidebarItem(
              id: 'cli_ai',
              label: 'Workflow AI Copilot',
              icon: Icons.auto_awesome_outlined,
              tab: 9,
              v2SubTab: 4,
            ),
            NorthstarSidebarItem(
              id: 'cli_analytics',
              label: 'Analytics',
              icon: Icons.bar_chart_rounded,
              tab: 7,
            ),
          ],
        ),
      ];

    // Agency mode: multi-member studio overview, contracts, revenue splits, and chat.
    case 'AGENCY':
      return [
        NorthstarSidebarGroup(
          heading: 'AGENCY STUDIO',
          items: [
            NorthstarSidebarItem(
              id: 'ag_overview',
              label: 'Agency & Team Studio',
              icon: Icons.apartment_rounded,
              badge: service.organizations.isNotEmpty
                  ? '${service.organizations.length}'
                  : null,
              tab: 6,
            ),
            const NorthstarSidebarItem(
              id: 'ag_contracts',
              label: 'Active Contracts',
              icon: Icons.work_outline_rounded,
              tab: 1,
            ),
            const NorthstarSidebarItem(
              id: 'ag_wallet',
              label: 'Revenue & Splits',
              icon: Icons.account_balance_wallet_outlined,
              tab: 3,
              walletSubTab: 0,
            ),
            const NorthstarSidebarItem(
              id: 'ag_messages',
              label: 'Messages',
              icon: Icons.chat_bubble_outline_rounded,
              tab: 1,
              isMessages: true,
            ),
          ],
        ),
      ];

    // Admin mode: platform governance & moderation console.
    case 'ADMIN':
      return [
        const NorthstarSidebarGroup(
          heading: 'PLATFORM GOVERNANCE',
          items: [
            NorthstarSidebarItem(
              id: 'adm_console',
              label: 'Platform Control Centre',
              icon: Icons.admin_panel_settings_outlined,
              tab: 8,
            ),
          ],
        ),
      ];

    // Default (Freelancer mode): job discovery, seller studio, active work, payouts, and profile.
    default:
      return [
        const NorthstarSidebarGroup(
          heading: 'OVERVIEW',
          items: [
            NorthstarSidebarItem(
              id: 'fr_dashboard',
              label: 'Dashboard',
              icon: Icons.layers_outlined,
              tab: 0,
            ),
            NorthstarSidebarItem(
              id: 'fr_alerts',
              label: 'Activity & Alerts',
              icon: Icons.notifications_none_rounded,
              tab: 7,
            ),
          ],
        ),
        NorthstarSidebarGroup(
          heading: 'FIND WORK',
          items: [
            NorthstarSidebarItem(
              id: 'fr_browse_jobs',
              label: 'Browse Jobs',
              icon: Icons.explore_outlined,
              badge: service.gigs.isNotEmpty ? '${service.gigs.length}' : null,
              tab: 0,
            ),
            const NorthstarSidebarItem(
              id: 'fr_adv_search',
              label: 'Advanced Search',
              icon: Icons.search_rounded,
              tab: 2,
              savedOnly: false,
            ),
            const NorthstarSidebarItem(
              id: 'fr_saved_jobs',
              label: 'Saved Jobs',
              icon: Icons.bookmark_border_rounded,
              tab: 2,
              savedOnly: true,
            ),
            NorthstarSidebarItem(
              id: 'fr_proposals',
              label: 'My Proposals',
              icon: Icons.description_outlined,
              badge: service.myProposals.isNotEmpty
                  ? '${service.myProposals.length}'
                  : null,
              tab: 7,
            ),
            const NorthstarSidebarItem(
              id: 'fr_invitations',
              label: 'Invitations',
              icon: Icons.mail_outline_rounded,
              tab: 0,
            ),
          ],
        ),
        const NorthstarSidebarGroup(
          heading: 'SELLER STUDIO',
          items: [
            NorthstarSidebarItem(
              id: 'fr_services',
              label: 'My Services',
              icon: Icons.inventory_2_outlined,
              tab: 9,
              v2SubTab: 0,
            ),
            NorthstarSidebarItem(
              id: 'fr_orders',
              label: 'Service Orders',
              icon: Icons.receipt_long_outlined,
              tab: 9,
              v2SubTab: 1,
            ),
            NorthstarSidebarItem(
              id: 'fr_offers',
              label: 'Custom Offers',
              icon: Icons.local_offer_outlined,
              tab: 9,
              v2SubTab: 2,
            ),
            NorthstarSidebarItem(
              id: 'fr_consultations',
              label: 'Consultations & Retainers',
              icon: Icons.videocam_outlined,
              tab: 9,
              v2SubTab: 2,
            ),
          ],
        ),
        const NorthstarSidebarGroup(
          heading: 'PROJECT MANAGEMENT',
          items: [
            NorthstarSidebarItem(
              id: 'fr_contracts',
              label: 'Active Contracts',
              icon: Icons.work_outline_rounded,
              tab: 1,
            ),
            NorthstarSidebarItem(
              id: 'fr_milestones',
              label: 'Milestones & Escrow',
              icon: Icons.shield_outlined,
              tab: 1,
            ),
            NorthstarSidebarItem(
              id: 'fr_tasks',
              label: 'Tasks & Time Tracker',
              icon: Icons.schedule_rounded,
              tab: 1,
            ),
          ],
        ),
        const NorthstarSidebarGroup(
          heading: 'COMMUNICATION',
          items: [
            NorthstarSidebarItem(
              id: 'fr_messages',
              label: 'Messages',
              icon: Icons.chat_bubble_outline_rounded,
              tab: 1,
              isMessages: true,
            ),
          ],
        ),
        const NorthstarSidebarGroup(
          heading: 'FINANCIAL CENTRE',
          items: [
            NorthstarSidebarItem(
              id: 'fr_earnings',
              label: 'Earnings Overview',
              icon: Icons.attach_money_rounded,
              tab: 3,
              walletSubTab: 0,
            ),
            NorthstarSidebarItem(
              id: 'fr_tx',
              label: 'Transactions & Invoices',
              icon: Icons.account_balance_wallet_outlined,
              tab: 3,
              walletSubTab: 1,
            ),
            NorthstarSidebarItem(
              id: 'fr_withdraw',
              label: 'Withdrawals & Bank/UPI',
              icon: Icons.account_balance_outlined,
              tab: 3,
              walletSubTab: 2,
            ),
          ],
        ),
        const NorthstarSidebarGroup(
          heading: 'PROFILE & TOOLS',
          items: [
            NorthstarSidebarItem(
              id: 'fr_profile',
              label: 'My Profile & Skills',
              icon: Icons.person_outline_rounded,
              tab: 7,
            ),
            NorthstarSidebarItem(
              id: 'fr_portfolio',
              label: 'Portfolio Showcase',
              icon: Icons.folder_outlined,
              tab: 9,
              v2SubTab: 3,
            ),
            NorthstarSidebarItem(
              id: 'fr_ai',
              label: 'Workflow AI Copilot',
              icon: Icons.auto_awesome_outlined,
              tab: 9,
              v2SubTab: 4,
            ),
            NorthstarSidebarItem(
              id: 'fr_analytics',
              label: 'Analytics',
              icon: Icons.bar_chart_rounded,
              tab: 7,
            ),
          ],
        ),
      ];
  }
}
