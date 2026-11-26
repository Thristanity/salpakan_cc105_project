/// MODEL: MatchAction
/// The six `match-action` commands the client may send.
/// Used by MatchService.matchAction and the in-match action buttons.
library;

/// A non-move command accepted by the `match-action` Edge Function.
enum MatchAction {
  resign('RESIGN', 'Resign', true),
  offerDraw('OFFER_DRAW', 'Offer draw', false),
  acceptDraw('ACCEPT_DRAW', 'Accept draw', false),
  declineDraw('DECLINE_DRAW', 'Decline draw', false),
  claimTimeout('CLAIM_TIMEOUT', 'Claim timeout', true),
  cancel('CANCEL', 'Cancel match', true);

  const MatchAction(this.wireValue, this.label, this.needsConfirmation);

  /// Value stored in the `action` field of the request body.
  final String wireValue;

  /// Button label for the action sheet.
  final String label;

  /// True when the UI must ask "are you sure?" before sending.
  final bool needsConfirmation;
}
