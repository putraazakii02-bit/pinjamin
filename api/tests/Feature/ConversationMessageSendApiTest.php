<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Conversation;
use App\Models\Item;
use App\Models\Message;
use App\Models\RentalRequest;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Tests\TestCase;

class ConversationMessageSendApiTest extends TestCase
{
    use DatabaseTransactions;

    protected $connectionsToTransact = ['mysql'];

    public function test_borrower_and_owner_can_send_messages_to_active_conversation(): void
    {
        $fixture = $this->createConversationFixture();
        $participants = [
            [$fixture['borrower'], 'Pesan dari borrower.'],
            [$fixture['owner'], 'Pesan dari owner.'],
        ];

        foreach ($participants as [$sender, $content]) {
            $countBefore = $this->messageCount($fixture['conversation']);

            $response = $this->sendAs($sender, $fixture['rentalRequest'], [
                'content' => $content,
            ])->assertCreated();

            $this->assertSame(
                $countBefore + 1,
                $this->messageCount($fixture['conversation'])
            );
            $this->assertDatabaseHas('messages', [
                'id' => $response->json('data.id'),
                'conversation_id' => $fixture['conversation']->id,
                'sender_id' => $sender->id,
                'content' => $content,
                'read_at' => null,
            ], 'mysql');

            $savedMessage = Message::on('mysql')->findOrFail($response->json('data.id'));
            $savedConversation = Conversation::on('mysql')->findOrFail($fixture['conversation']->id);
            $this->assertEquals($savedMessage->created_at, $savedConversation->last_message_at);
        }
    }

    public function test_payload_sender_id_cannot_impersonate_another_user(): void
    {
        $fixture = $this->createConversationFixture();
        $otherUser = $this->createUser();
        $content = 'Pesan dengan sender_id payload palsu.';
        $countBefore = $this->messageCount($fixture['conversation']);

        $this->sendAs($fixture['borrower'], $fixture['rentalRequest'], [
            'content' => $content,
            'sender_id' => $otherUser->id,
        ])->assertCreated();

        $this->assertSame(
            $countBefore + 1,
            $this->messageCount($fixture['conversation'])
        );
        $this->assertDatabaseHas('messages', [
            'conversation_id' => $fixture['conversation']->id,
            'sender_id' => $fixture['borrower']->id,
            'content' => $content,
        ], 'mysql');
        $this->assertDatabaseMissing('messages', [
            'conversation_id' => $fixture['conversation']->id,
            'sender_id' => $otherUser->id,
            'content' => $content,
        ], 'mysql');
    }

    public function test_active_participant_cannot_send_to_closed_conversation(): void
    {
        $fixture = $this->createConversationFixture();
        $previousMessage = $fixture['conversation']->messages()->create([
            'sender_id' => $fixture['borrower']->id,
            'content' => 'Pesan yang dikirim sebelum percakapan ditutup.',
        ]);
        $fixture['conversation']->last_message_at = $previousMessage->created_at;
        $fixture['conversation']->save();
        $fixture['conversation']->status = 'closed';
        $fixture['conversation']->save();
        $this->assertDatabaseHas('conversations', [
            'id' => $fixture['conversation']->id,
            'status' => 'closed',
        ], 'mysql');
        $this->assertNotNull($this->lastMessageAt($fixture['conversation']));

        $this->assertRejectedWithoutChanges(
            $fixture['conversation'],
            409,
            fn () => $this->sendAs($fixture['borrower'], $fixture['rentalRequest'], [
                'content' => 'Pesan tidak boleh terkirim ke percakapan tertutup.',
            ])
        );
    }

    public function test_request_without_token_cannot_send_message(): void
    {
        $fixture = $this->createConversationFixture();
        $this->app['auth']->forgetGuards();

        $this->assertRejectedWithoutChanges(
            $fixture['conversation'],
            401,
            fn () => $this->postJson($this->endpoint($fixture['rentalRequest']), [
                'content' => 'Pesan tanpa autentikasi.',
            ])
        );
    }

    public function test_non_participant_student_and_admin_cannot_send_message(): void
    {
        $fixture = $this->createConversationFixture();
        $student = $this->createUser();
        $admin = $this->createUser('active', 'admin');

        $this->assertRejectedWithoutChanges(
            $fixture['conversation'],
            403,
            fn () => $this->sendAs($student, $fixture['rentalRequest'], [
                'content' => 'Pesan dari mahasiswa di luar percakapan.',
            ])
        );
        $this->assertRejectedWithoutChanges(
            $fixture['conversation'],
            403,
            fn () => $this->sendAs($admin, $fixture['rentalRequest'], [
                'content' => 'Pesan dari admin.',
            ])
        );
    }

    public function test_suspended_or_deactivated_participants_cannot_send_message(): void
    {
        $fixture = $this->createConversationFixture();

        foreach (['borrower', 'owner'] as $participantRole) {
            foreach (['suspended', 'deactivated'] as $accountStatus) {
                $participant = $fixture[$participantRole];
                $participant->account_status = $accountStatus;
                $participant->save();

                $this->assertRejectedWithoutChanges(
                    $fixture['conversation'],
                    403,
                    fn () => $this->sendAs($participant, $fixture['rentalRequest'], [
                        'content' => 'Pesan dari akun tidak aktif.',
                    ])
                );

                $participant->account_status = 'active';
                $participant->save();
            }
        }
    }

    public function test_student_cannot_send_when_either_conversation_party_is_admin(): void
    {
        $ownerIsAdmin = $this->createConversationFixture('student', 'admin');
        $this->assertRejectedWithoutChanges(
            $ownerIsAdmin['conversation'],
            403,
            fn () => $this->sendAs(
                $ownerIsAdmin['borrower'],
                $ownerIsAdmin['rentalRequest'],
                ['content' => 'Pesan borrower saat owner adalah admin.']
            )
        );

        $borrowerIsAdmin = $this->createConversationFixture('admin', 'student');
        $this->assertRejectedWithoutChanges(
            $borrowerIsAdmin['conversation'],
            403,
            fn () => $this->sendAs(
                $borrowerIsAdmin['owner'],
                $borrowerIsAdmin['rentalRequest'],
                ['content' => 'Pesan owner saat borrower adalah admin.']
            )
        );
    }

    /**
     * @return array{
     *     borrower: User,
     *     owner: User,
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
            'name' => 'Conversation send category ' . Str::uuid(),
            'is_active' => true,
        ]);
        $item = Item::on('mysql')->create([
            'owner_id' => $owner->id,
            'category_id' => $category->id,
            'title' => 'Conversation send item ' . Str::uuid(),
            'description' => 'Item description for conversation send testing.',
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

    private function assertRejectedWithoutChanges(
        Conversation $conversation,
        int $status,
        callable $request
    ): void {
        $countBefore = $this->messageCount($conversation);
        $lastMessageAtBefore = $this->lastMessageAt($conversation);

        $request()->assertStatus($status);

        $this->assertSame($countBefore, $this->messageCount($conversation));
        $this->assertSame(
            $lastMessageAtBefore,
            $this->lastMessageAt($conversation)
        );
    }

    private function messageCount(Conversation $conversation): int
    {
        return Message::on('mysql')
            ->where('conversation_id', $conversation->id)
            ->count();
    }

    private function lastMessageAt(Conversation $conversation): mixed
    {
        return DB::connection('mysql')
            ->table('conversations')
            ->where('id', $conversation->id)
            ->value('last_message_at');
    }

    private function endpoint(RentalRequest $rentalRequest): string
    {
        return '/api/rental-requests/' . $rentalRequest->id . '/conversation/messages';
    }

    /**
     * @param array<string, mixed> $payload
     */
    private function sendAs(
        User $user,
        RentalRequest $rentalRequest,
        array $payload
    ): \Illuminate\Testing\TestResponse {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('conversation-message-send-test')->plainTextToken)
            ->postJson($this->endpoint($rentalRequest), $payload);
    }
}
