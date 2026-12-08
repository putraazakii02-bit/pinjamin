<?php

namespace Tests\Feature;

use App\Models\InAppNotification;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class InAppNotificationListApiTest extends TestCase
{
    use DatabaseTransactions;

    protected $connectionsToTransact = ['mysql'];

    public function test_active_student_sees_only_own_notifications_in_contract_order(): void
    {
        $student = $this->createUser();
        $otherUser = $this->createUser();

        $olderUnread = $this->createNotification(
            $student,
            'rental_request',
            'Permintaan sewa',
            'Ada permintaan sewa baru.',
            ['rental_request_id' => 101, 'item' => ['id' => 20, 'title' => 'Kamera']],
            null,
            '2035-05-10 10:00:00'
        );
        $sameTimeRead = $this->createNotification(
            $student,
            'payment',
            'Pembayaran',
            'Pembayaran telah dikonfirmasi.',
            null,
            '2035-05-10 12:30:00',
            '2035-05-10 12:00:00'
        );
        $sameTimeUnread = $this->createNotification(
            $student,
            'conversation_message',
            'Pesan baru',
            'Owner mengirim pesan.',
            ['conversation_id' => 300, 'message_id' => 400],
            null,
            '2035-05-10 12:00:00'
        );
        $this->createNotification(
            $otherUser,
            'rental_request',
            'Notifikasi pengguna lain',
            'Tidak boleh muncul.',
            ['rental_request_id' => 999],
            null,
            '2035-05-10 13:00:00'
        );

        $response = $this->getAs($student)->assertOk();
        $notifications = $response->json('data');

        $this->assertSame(
            [$sameTimeUnread->id, $sameTimeRead->id, $olderUnread->id],
            array_column($notifications, 'id')
        );

        $expectedKeys = ['id', 'type', 'title', 'body', 'data', 'read_at', 'created_at'];
        sort($expectedKeys);
        foreach ($notifications as $notification) {
            $actualKeys = array_keys($notification);
            sort($actualKeys);
            $this->assertSame($expectedKeys, $actualKeys);
        }

        $expectedData = [
            'rental_request_id' => 101,
            'item' => ['id' => 20, 'title' => 'Kamera'],
        ];
        $actualData = $notifications[2]['data'];
        ksort($expectedData);
        ksort($actualData);
        ksort($expectedData['item']);
        ksort($actualData['item']);
        $this->assertSame($expectedData, $actualData);
        $this->assertNull($notifications[1]['data']);
        $this->assertNull($notifications[2]['read_at']);
        $this->assertSame('2035-05-10T12:30:00.000000Z', $notifications[1]['read_at']);

        $this->assertNull($this->readAt($olderUnread));
        $this->assertSame('2035-05-10 12:30:00', $this->readAt($sameTimeRead));
        $this->assertNull($this->readAt($sameTimeUnread));
    }

    public function test_active_admin_sees_only_notifications_for_admin_account(): void
    {
        $admin = $this->createUser('active', 'admin');
        $student = $this->createUser();
        $adminNotification = $this->createNotification(
            $admin,
            'admin_report',
            'Laporan baru',
            'Ada laporan yang perlu ditinjau.',
            ['report_id' => 50],
            null,
            '2035-05-10 10:00:00'
        );
        $this->createNotification(
            $student,
            'rental_request',
            'Permintaan sewa',
            'Notifikasi milik student.',
            null,
            null,
            '2035-05-10 11:00:00'
        );

        $response = $this->getAs($admin)->assertOk();

        $this->assertSame(
            [$adminNotification->id],
            array_column($response->json('data'), 'id')
        );
    }

    public function test_active_user_without_notifications_gets_empty_list(): void
    {
        $user = $this->createUser();
        $otherUser = $this->createUser();
        $this->createNotification(
            $otherUser,
            'rental_request',
            'Permintaan sewa',
            'Notifikasi milik pengguna lain.',
            null,
            null,
            '2035-05-10 10:00:00'
        );

        $this->getAs($user)
            ->assertOk()
            ->assertExactJson(['data' => []]);
    }

    public function test_notifications_require_authentication_and_an_active_account(): void
    {
        $this->app['auth']->forgetGuards();
        $this->getJson('/api/notifications')->assertUnauthorized();

        foreach (['suspended', 'deactivated'] as $accountStatus) {
            $user = $this->createUser($accountStatus);
            $this->getAs($user)->assertForbidden();
        }
    }

    private function createUser(string $accountStatus = 'active', string $role = 'student'): User
    {
        $user = User::factory()->create();
        $user->account_status = $accountStatus;
        $user->role = $role;
        $user->save();

        return $user;
    }

    /**
     * @param array<string, mixed>|null $data
     */
    private function createNotification(
        User $user,
        string $type,
        string $title,
        string $body,
        ?array $data,
        ?string $readAt,
        string $createdAt
    ): InAppNotification {
        $notification = new InAppNotification();
        $notification->setConnection('mysql');
        $notification->user_id = $user->id;
        $notification->type = $type;
        $notification->title = $title;
        $notification->body = $body;
        $notification->data = $data;
        $notification->read_at = $readAt === null ? null : Carbon::parse($readAt);
        $notification->created_at = Carbon::parse($createdAt);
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

    private function getAs(User $user): \Illuminate\Testing\TestResponse
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('in-app-notification-list-test')->plainTextToken)
            ->getJson('/api/notifications');
    }
}
