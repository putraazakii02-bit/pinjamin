<?php

namespace Tests\Feature;

use App\Models\InAppNotification;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

class InAppNotificationMarkReadApiTest extends TestCase
{
    use DatabaseTransactions;

    protected $connectionsToTransact = ['mysql'];

    public function test_active_user_can_mark_own_notification_as_read(): void
    {
        $user = $this->createUser();
        $notification = $this->createNotification($user);
        $now = Carbon::parse('2035-05-10 14:15:16');
        Carbon::setTestNow($now);

        try {
            $response = $this->patchAs($user, $notification->id);

            $response->assertOk()
                ->assertJsonPath('id', $notification->id)
                ->assertJsonPath('read_at', $now->toJSON());
            $this->assertSame(
                '2035-05-10 14:15:16',
                $this->readAt($notification)
            );
        } finally {
            Carbon::setTestNow();
        }
    }

    public function test_user_cannot_mark_another_users_notification_as_read(): void
    {
        $user = $this->createUser();
        $otherUser = $this->createUser();
        $notification = $this->createNotification($otherUser);

        $this->patchAs($user, $notification->id)->assertNotFound();

        $this->assertNull($this->readAt($notification));
    }

    public function test_marking_notification_as_read_requires_authentication(): void
    {
        $user = $this->createUser();
        $notification = $this->createNotification($user);
        $this->app['auth']->forgetGuards();

        $this->patchJson("/api/notifications/{$notification->id}/read")
            ->assertUnauthorized();

        $this->assertNull($this->readAt($notification));
    }

    public function test_marking_notification_as_read_requires_an_active_account(): void
    {
        $notificationIds = [];
        foreach (['suspended', 'deactivated'] as $accountStatus) {
            $user = $this->createUser($accountStatus);
            $notificationIds[] = [$user, $this->createNotification($user)];
        }

        foreach ($notificationIds as [$user, $notification]) {
            $this->patchAs($user, $notification->id)->assertForbidden();
            $this->assertNull($this->readAt($notification));
        }
    }

    public function test_marking_already_read_notification_preserves_its_timestamp(): void
    {
        $user = $this->createUser();
        $notification = $this->createNotification($user, '2035-05-10 12:30:00');
        $now = Carbon::parse('2035-05-10 14:15:16');
        Carbon::setTestNow($now);

        try {
            $this->patchAs($user, $notification->id)
                ->assertOk()
                ->assertJsonPath(
                    'read_at',
                    Carbon::parse('2035-05-10 12:30:00')->toJSON()
                );

            $this->assertSame(
                '2035-05-10 12:30:00',
                $this->readAt($notification)
            );
        } finally {
            Carbon::setTestNow();
        }
    }

    private function createUser(string $accountStatus = 'active'): User
    {
        $user = User::factory()->create();
        $user->account_status = $accountStatus;
        $user->save();

        return $user;
    }

    private function createNotification(
        User $user,
        ?string $readAt = null
    ): InAppNotification {
        $notification = new InAppNotification;
        $notification->setConnection('mysql');
        $notification->user_id = $user->id;
        $notification->type = 'rental_request';
        $notification->title = 'Permintaan sewa';
        $notification->body = 'Ada permintaan sewa baru.';
        $notification->data = ['rental_request_id' => 101];
        $notification->read_at = $readAt === null ? null : Carbon::parse($readAt);
        $notification->created_at = Carbon::parse('2035-05-10 10:00:00');
        $notification->save();

        return $notification;
    }

    private function readAt(InAppNotification $notification): ?string
    {
        return DB::connection('mysql')
            ->table('notifications')
            ->where('id', $notification->id)
            ->value('read_at');
    }

    private function patchAs(User $user, int $notificationId): TestResponse
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken(
            $user->createToken('in-app-notification-mark-read-test')->plainTextToken
        )->patchJson("/api/notifications/{$notificationId}/read");
    }
}
