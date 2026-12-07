<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Conversation;
use App\Models\Item;
use App\Models\Message;
use App\Models\RentalRequest;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;
use Tests\TestCase;

class ConversationMessageReadApiTest extends TestCase
{
    use DatabaseTransactions;

    protected $connectionsToTransact = ['mysql'];

    public function test_borrower_and_owner_can_read_active_and_closed_conversations(): void
    {
        $fixture = $this->createConversationFixture();

        foreach (['active', 'closed'] as $status) {
            $fixture['conversation']->status = $status;
            $fixture['conversation']->save();
            $this->assertDatabaseHas('conversations', [
                'id' => $fixture['conversation']->id,
                'status' => $status,
            ], 'mysql');

            $this->getAs($fixture['borrower'], $fixture['rentalRequest'])
                ->assertOk()
                ->assertExactJson(['data' => []]);
            $this->getAs($fixture['owner'], $fixture['rentalRequest'])
                ->assertOk()
                ->assertExactJson(['data' => []]);
        }
    }

    public function test_active_non_participant_student_and_admin_cannot_read_conversation(): void
    {
        $fixture = $this->createConversationFixture();
        $student = $this->createUser();
        $admin = $this->createUser('active', 'admin');

        $this->getAs($student, $fixture['rentalRequest'])->assertForbidden();
        $this->getAs($admin, $fixture['rentalRequest'])->assertForbidden();
    }

    public function test_suspended_or_deactivated_participants_cannot_read_conversation(): void
    {
        $fixture = $this->createConversationFixture();

        foreach (['borrower', 'owner'] as $participantRole) {
            foreach (['suspended', 'deactivated'] as $accountStatus) {
                $participant = $fixture[$participantRole];
                $participant->account_status = $accountStatus;
                $participant->save();

                $this->getAs($participant, $fixture['rentalRequest'])->assertForbidden();

                $participant->account_status = 'active';
                $participant->save();
            }
        }
    }

    public function test_request_without_token_cannot_read_conversation(): void
    {
        $fixture = $this->createConversationFixture();

        $this->getJson($this->endpoint($fixture['rentalRequest']))->assertUnauthorized();
    }

    public function test_student_participant_cannot_read_when_either_party_is_admin(): void
    {
        $ownerIsAdmin = $this->createConversationFixture('student', 'admin');
        $this->getAs($ownerIsAdmin['borrower'], $ownerIsAdmin['rentalRequest'])
            ->assertForbidden();

        $borrowerIsAdmin = $this->createConversationFixture('admin', 'student');
        $this->getAs($borrowerIsAdmin['owner'], $borrowerIsAdmin['rentalRequest'])
            ->assertForbidden();
    }

    public function test_conversation_messages_returns_only_requested_conversation_in_order(): void
    {
        $firstConversation = $this->createConversationFixture();
        $secondConversation = $this->createConversationFixture();

        $latestMessage = $this->createMessage(
            $firstConversation['conversation'],
            $firstConversation['borrower'],
            'Pesan terbaru percakapan pertama.',
            '2035-05-10 12:00:00'
        );
        $earliestMessage = $this->createMessage(
            $firstConversation['conversation'],
            $firstConversation['owner'],
            'Pesan awal percakapan pertama.',
            '2035-05-10 10:00:00'
        );
        $sameTimeMessage = $this->createMessage(
            $firstConversation['conversation'],
            $firstConversation['borrower'],
            'Pesan dengan waktu sama percakapan pertama.',
            '2035-05-10 10:00:00'
        );
        $this->createMessage(
            $secondConversation['conversation'],
            $secondConversation['borrower'],
            'Pesan percakapan kedua.',
            '2035-05-10 09:00:00'
        );
        $this->createMessage(
            $secondConversation['conversation'],
            $secondConversation['owner'],
            'Pesan lain percakapan kedua.',
            '2035-05-10 11:00:00'
        );

        $response = $this->getAs(
            $firstConversation['borrower'],
            $firstConversation['rentalRequest']
        )->assertOk();

        $this->assertSame(
            [$earliestMessage->id, $sameTimeMessage->id, $latestMessage->id],
            array_column($response->json('data'), 'id')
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
            'name' => 'Conversation read category ' . Str::uuid(),
            'is_active' => true,
        ]);
        $item = Item::on('mysql')->create([
            'owner_id' => $owner->id,
            'category_id' => $category->id,
            'title' => 'Conversation read item ' . Str::uuid(),
            'description' => 'Item description for conversation read testing.',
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

    private function createMessage(
        Conversation $conversation,
        User $sender,
        string $content,
        string $createdAt
    ): Message {
        $message = new Message();
        $message->setConnection('mysql');
        $message->conversation_id = $conversation->id;
        $message->sender_id = $sender->id;
        $message->content = $content;
        $message->created_at = Carbon::parse($createdAt);
        $message->updated_at = Carbon::parse($createdAt);
        $message->save();

        return $message;
    }

    private function endpoint(RentalRequest $rentalRequest): string
    {
        return '/api/rental-requests/' . $rentalRequest->id . '/conversation/messages';
    }

    private function getAs(User $user, RentalRequest $rentalRequest): \Illuminate\Testing\TestResponse
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($user->createToken('conversation-message-read-test')->plainTextToken)
            ->getJson($this->endpoint($rentalRequest));
    }
}
