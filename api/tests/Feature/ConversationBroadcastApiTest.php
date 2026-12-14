<?php

namespace Tests\Feature;

use App\Events\ConversationMessageSent;
use App\Models\Category;
use App\Models\Conversation;
use App\Models\Item;
use App\Models\Message;
use App\Models\RentalRequest;
use App\Models\User;
use Illuminate\Broadcasting\BroadcastEvent;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Database\DatabaseTransactionsManager;
use Illuminate\Support\Facades\Broadcast;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Str;
use Tests\TestCase;

class ConversationBroadcastApiTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        config([
            'broadcasting.default' => 'reverb',
            'broadcasting.connections.reverb' => [
                'driver' => 'reverb',
                'key' => 'test-key',
                'secret' => 'test-secret',
                'app_id' => 'test-app',
                'options' => [
                    'host' => '127.0.0.1',
                    'port' => 8080,
                    'scheme' => 'http',
                    'useTLS' => false,
                ],
                'client_options' => [],
            ],
        ]);

        Broadcast::setDefaultDriver('reverb');
        require base_path('routes/channels.php');
    }

    public function test_borrower_and_owner_can_authenticate_to_their_private_conversation_channel(): void
    {
        $this->runInTransaction(function (): void {
            $fixture = $this->createConversationFixture();

            foreach ([$fixture['borrower'], $fixture['owner']] as $participant) {
                $response = $this->authorizeChannelAs($participant, $fixture['rentalRequest']);
                $this->assertSame(200, $response->status(), $response->getContent());
                $response->assertJsonStructure(['auth']);
            }
        });
    }

    public function test_admin_non_participant_and_inactive_accounts_cannot_authenticate_to_channel(): void
    {
        $this->runInTransaction(function (): void {
            $fixture = $this->createConversationFixture();
            $outsider = $this->createUser();
            $admin = $this->createUser('active', 'admin');

            $this->authorizeChannelAs($outsider, $fixture['rentalRequest'])->assertForbidden();
            $this->authorizeChannelAs($admin, $fixture['rentalRequest'])->assertForbidden();

            foreach (['borrower', 'owner'] as $participantKey) {
                foreach (['suspended', 'deactivated'] as $accountStatus) {
                    $inactiveParticipant = $fixture[$participantKey];
                    $inactiveParticipant->account_status = $accountStatus;
                    $inactiveParticipant->save();

                    $this->authorizeChannelAs($inactiveParticipant, $fixture['rentalRequest'])
                        ->assertForbidden();

                    $inactiveParticipant->account_status = 'active';
                    $inactiveParticipant->save();
                }
            }

            $adminParty = $this->createConversationFixture('admin', 'student');
            $this->authorizeChannelAs($adminParty['owner'], $adminParty['rentalRequest'])
                ->assertForbidden();

            $adminOwner = $this->createConversationFixture('student', 'admin');
            $this->authorizeChannelAs($adminOwner['borrower'], $adminOwner['rentalRequest'])
                ->assertForbidden();

            $withoutConversation = $this->createConversationFixture();
            $withoutConversation['conversation']->delete();
            $this->authorizeChannelAs(
                $withoutConversation['borrower'],
                $withoutConversation['rentalRequest']
            )->assertForbidden();
        });
    }

    public function test_message_broadcast_is_queued_after_message_is_committed(): void
    {
        $connection = DB::connection('mysql');
        $transactions = new DatabaseTransactionsManager();
        $this->app->instance('db.transactions', $transactions);
        $connection->setTransactionManager($transactions);
        $connection->beginTransaction();

        $fixture = null;
        $dispatchState = null;
        Queue::fake();

        Event::listen(ConversationMessageSent::class, function (
            ConversationMessageSent $event
        ) use (&$dispatchState, $connection): void {
            $dispatchState = [
                'message_exists' => $connection->table('messages')
                    ->where('id', $event->message->id)
                    ->exists(),
                'transaction_level' => $connection->transactionLevel(),
            ];
        });

        try {
            $this->assertSame(1, $connection->transactionLevel());
            $fixture = $this->createConversationFixture();
            $response = $this->sendMessageAs(
                $fixture['borrower'],
                $fixture['rentalRequest'],
                'Pesan yang disiarkan setelah commit.'
            )->assertCreated();
            $messageId = $response->json('data.id');

            $this->assertDatabaseHas('messages', [
                'id' => $messageId,
                'conversation_id' => $fixture['conversation']->id,
                'sender_id' => $fixture['borrower']->id,
            ], 'mysql');
            Queue::assertNothingPushed();

            $connection->commit();

            $this->assertSame([
                'message_exists' => true,
                'transaction_level' => 0,
            ], $dispatchState);
            Queue::assertPushed(
                BroadcastEvent::class,
                fn (BroadcastEvent $broadcastEvent): bool => $broadcastEvent->event instanceof ConversationMessageSent
                    && $broadcastEvent->event->message->id === $messageId
                    && $broadcastEvent->event->broadcastOn()[0] instanceof PrivateChannel
                    && $broadcastEvent->event->broadcastOn()[0]->name ===
                        'private-rental-requests.' . $fixture['rentalRequest']->id
            );
        } finally {
            while ($connection->transactionLevel() > 0) {
                $connection->rollBack();
            }

            if ($fixture !== null) {
                $this->deleteCommittedFixture($fixture);
            }
        }
    }

    /**
     * @return array{
     *     borrower: User,
     *     owner: User,
     *     category: Category,
     *     item: Item,
     *     rentalRequest: RentalRequest,
     *     conversation: Conversation
     * }
     */
    private function createConversationFixture(
        string $borrowerRole = 'student',
        string $ownerRole = 'student'
    ): array {
        $borrower = $this->createUser('active', $borrowerRole);
        $owner = $this->createUser('active', $ownerRole);
        $category = Category::on('mysql')->create([
            'name' => 'Conversation broadcast category ' . Str::uuid(),
            'is_active' => true,
        ]);
        $item = Item::on('mysql')->create([
            'owner_id' => $owner->id,
            'category_id' => $category->id,
            'title' => 'Conversation broadcast item ' . Str::uuid(),
            'description' => 'Item description for conversation broadcast testing.',
            'daily_price' => '25.50',
            'item_condition' => 'good',
            'condition_notes' => null,
            'listing_status' => 'active',
        ]);

        $rentalRequest = new RentalRequest();
        $rentalRequest->setConnection('mysql');
        $rentalRequest->item_id = $item->id;
        $rentalRequest->borrower_id = $borrower->id;
        $rentalRequest->status = 'pending';
        $rentalRequest->save();

        $conversation = $rentalRequest->conversation()->create([]);

        return [
            'borrower' => $borrower,
            'owner' => $owner,
            'category' => $category,
            'item' => $item,
            'rentalRequest' => $rentalRequest,
            'conversation' => $conversation,
        ];
    }

    private function createUser(string $accountStatus = 'active', string $role = 'student'): User
    {
        $user = User::factory()->create();
        $user->account_status = $accountStatus;
        $user->role = $role;
        $user->save();

        return $user;
    }

    private function runInTransaction(callable $callback): void
    {
        $connection = DB::connection('mysql');
        $connection->beginTransaction();

        try {
            $callback();
        } finally {
            while ($connection->transactionLevel() > 0) {
                $connection->rollBack();
            }
        }
    }

    private function authorizeChannelAs(
        User $user,
        RentalRequest $rentalRequest
    ): \Illuminate\Testing\TestResponse
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken(
            $user->createToken('conversation-channel-test')->plainTextToken
        )->postJson('/broadcasting/auth', [
            'socket_id' => '1234.1234',
            'channel_name' => 'private-rental-requests.' . $rentalRequest->id,
        ]);
    }

    private function sendMessageAs(
        User $user,
        RentalRequest $rentalRequest,
        string $content
    ): \Illuminate\Testing\TestResponse {
        $this->app['auth']->forgetGuards();

        return $this->withToken(
            $user->createToken('conversation-broadcast-test')->plainTextToken
        )->postJson(
            '/api/rental-requests/' . $rentalRequest->id . '/conversation/messages',
            ['content' => $content]
        );
    }

    /**
     * @param array{
     *     borrower: User,
     *     owner: User,
     *     category: Category,
     *     item: Item,
     *     rentalRequest: RentalRequest,
     *     conversation: Conversation
     * } $fixture
     */
    private function deleteCommittedFixture(array $fixture): void
    {
        $connection = DB::connection('mysql');
        $userIds = [$fixture['borrower']->id, $fixture['owner']->id];

        $connection->table('messages')
            ->where('conversation_id', $fixture['conversation']->id)
            ->delete();
        $connection->table('conversations')
            ->where('id', $fixture['conversation']->id)
            ->delete();
        $connection->table('rental_requests')
            ->where('id', $fixture['rentalRequest']->id)
            ->delete();
        $connection->table('items')
            ->where('id', $fixture['item']->id)
            ->delete();
        $connection->table('categories')
            ->where('id', $fixture['category']->id)
            ->delete();
        $connection->table('personal_access_tokens')
            ->where('tokenable_type', User::class)
            ->whereIn('tokenable_id', $userIds)
            ->delete();
        $connection->table('users')->whereIn('id', $userIds)->delete();
    }
}
