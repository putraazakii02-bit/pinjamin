<?php

use App\Models\RentalRequest;
use App\Models\User;
use Illuminate\Support\Facades\Broadcast;

Broadcast::channel('rental-requests.{rentalRequestId}', function (
    User $user,
    string $rentalRequestId
): bool {
    if ($user->account_status !== 'active' || $user->role !== 'student') {
        return false;
    }

    $rentalRequest = RentalRequest::query()
        ->with(['borrower', 'conversation'])
        ->find($rentalRequestId);

    if (
        ! $rentalRequest
        || ! $rentalRequest->conversation
        || $rentalRequest->borrower?->role !== 'student'
    ) {
        return false;
    }

    $item = $rentalRequest->item()
        ->withTrashed()
        ->with('owner')
        ->first();

    return $item?->owner?->role === 'student'
        && in_array((string) $user->getAuthIdentifier(), [
            (string) $rentalRequest->borrower_id,
            (string) $item->owner_id,
        ], true);
});
