import 'package:backend/backend.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  final user = requireUser(context);
  final container = context.read<AppContainer>();

  switch (context.request.method) {
    case HttpMethod.get:
      return Response.json(
        body: {
          'userId': user.id,
          'subscriptionTier': user.subscriptionTier,
          'isPro': user.isPro,
          'adFreeEnabled': user.adFreeEnabled,
        },
      );

    case HttpMethod.post:
      // Pro must only be granted after a payment provider confirms the
      // charge (e.g. from a verified Stripe webhook). Until billing is wired
      // up, self-service upgrades exist only in development.
      if (!container.config.allowUnpaidUpgrades) {
        throw ApiException(
          501,
          'Subscriptions are not available yet: no payment provider is configured.',
        );
      }
      final json = await readJsonBody(context);
      final updatedUser = container.authService.upgradeSubscription(
        user.id,
        plan: optString(json, 'plan') ?? 'annual',
        paymentMethod: optString(json, 'paymentMethod') ?? 'stripe',
      );
      return Response.json(
        body: {
          'message': 'Subscription upgraded to Pro (development mode, no payment taken)',
          'user': updatedUser.toJson(),
        },
      );

    case HttpMethod.delete:
      final updatedUser = container.authService.cancelSubscription(user.id);
      return Response.json(
        body: {
          'message': 'Subscription canceled and reverted to Free tier',
          'user': updatedUser.toJson(),
        },
      );

    default:
      return methodNotAllowed(['GET', 'POST', 'DELETE']);
  }
}
