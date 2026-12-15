<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\InAppNotificationResource;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class InAppNotificationController extends Controller
{
    public function index(Request $request): AnonymousResourceCollection
    {
        return InAppNotificationResource::collection(
            $request->user()
                ->inAppNotifications()
                ->orderByDesc('created_at')
                ->orderByDesc('id')
                ->get()
        );
    }

    public function markAsRead(Request $request, string $notification): InAppNotificationResource
    {
        $inAppNotification = $request->user()
            ->inAppNotifications()
            ->whereKey($notification)
            ->firstOrFail();

        if ($inAppNotification->read_at === null) {
            $inAppNotification->read_at = now();
            $inAppNotification->save();
        }

        return new InAppNotificationResource($inAppNotification);
    }
}
