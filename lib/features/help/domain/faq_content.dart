// The Help (11.6) FAQ: 4 groups of questions, all from the ARB files, so
// both languages have the same list. Search runs on the device over the
// current language's text.

import 'package:flutter/foundation.dart';

import '../../../core/utils/search_text.dart';
import '../../../l10n/app_localizations.dart';

@immutable
class FaqItem {
  const FaqItem({
    required this.id,
    required this.question,
    required this.answer,
  });

  /// Stable across languages, for the open/closed state.
  final String id;
  final String question;
  final String answer;
}

@immutable
class FaqGroup {
  const FaqGroup({required this.title, required this.items});

  final String title;
  final List<FaqItem> items;
}

/// The FAQ in [t]'s language, in the order of Stitch 11.6.
List<FaqGroup> faqContent(AppLocalizations t) => [
  FaqGroup(
    title: t.faqGroupBeforeBuying,
    items: [
      FaqItem(
        id: 'what_is_esim',
        question: t.faqWhatIsEsimQ,
        answer: t.faqWhatIsEsimA,
      ),
      FaqItem(
        id: 'device_support',
        question: t.faqDeviceSupportQ,
        answer: t.faqDeviceSupportA,
      ),
      FaqItem(id: 'calls', question: t.faqCallsQ, answer: t.faqCallsA),
    ],
  ),
  FaqGroup(
    title: t.faqGroupInstall,
    items: [
      FaqItem(
        id: 'when_install',
        question: t.faqWhenInstallQ,
        answer: t.faqWhenInstallA,
      ),
      FaqItem(
        id: 'no_internet',
        question: t.faqNoInternetQ,
        answer: t.faqNoInternetA,
      ),
      FaqItem(id: 'roaming', question: t.faqRoamingQ, answer: t.faqRoamingA),
    ],
  ),
  FaqGroup(
    title: t.faqGroupUsage,
    items: [
      FaqItem(id: 'usage', question: t.faqUsageQ, answer: t.faqUsageA),
      FaqItem(id: 'ran_out', question: t.faqRanOutQ, answer: t.faqRanOutA),
      FaqItem(
        id: 'multi_country',
        question: t.faqMultiCountryQ,
        answer: t.faqMultiCountryA,
      ),
    ],
  ),
  FaqGroup(
    title: t.faqGroupPayment,
    items: [
      FaqItem(
        id: 'payment_methods',
        question: t.faqPaymentMethodsQ,
        answer: t.faqPaymentMethodsA,
      ),
      FaqItem(id: 'cliq', question: t.faqCliqQ, answer: t.faqCliqA),
      FaqItem(id: 'refund', question: t.faqRefundQ, answer: t.faqRefundA),
    ],
  ),
];

/// The items of [groups] whose question or answer contains [query]
/// (folded: case, Arabic diacritics and letter variants are ignored).
/// Groups left empty are dropped; an empty query keeps everything.
List<FaqGroup> filterFaq(List<FaqGroup> groups, String query) {
  final q = foldSearchText(query);
  if (q.isEmpty) return groups;
  return [
    for (final group in groups)
      if (group.items.where((item) => _matches(item, q)).toList()
          case final items when items.isNotEmpty)
        FaqGroup(title: group.title, items: items),
  ];
}

bool _matches(FaqItem item, String foldedQuery) =>
    foldSearchText(item.question).contains(foldedQuery) ||
    foldSearchText(item.answer).contains(foldedQuery);
