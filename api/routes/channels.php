<?php

use App\Models\Conversation;
use App\Models\User;
use Illuminate\Support\Facades\Broadcast;

Broadcast::channel('conversations.{conversation}', function (
    User $user,
    Conversation $conversation
): bool {
    if ($user->account_status !== 'active' || $user->role !== 'student') {
        return false;
    }

    $rentalRequest = $conversation->rentalRequest()
        ->with('borrower')
        ->first();

    if (! $rentalRequest || $rentalRequest->borrower?->role !== 'student') {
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
