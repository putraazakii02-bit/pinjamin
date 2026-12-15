<?php

namespace Tests\Feature;

use App\Models\StudentProfile;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseTransactions;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Mockery;
use RuntimeException;
use Tests\TestCase;

class ProfilePhotoApiTest extends TestCase
{
    use DatabaseTransactions;

    protected $connectionsToTransact = ['mysql'];

    protected function setUp(): void
    {
        parent::setUp();

        Storage::fake('local');
        Storage::fake('public');
    }

    public function test_student_can_upload_replace_read_and_delete_their_photo(): void
    {
        $student = $this->createStudent();
        $firstFile = $this->fakeImage('first.png');
        $firstContents = file_get_contents($firstFile->getRealPath());

        $upload = $this->uploadPhoto($student, $firstFile)
            ->assertOk()
            ->assertJsonPath('data.profile_photo_url', route('api.user.profile-photo'));
        $firstPath = $student->studentProfile->fresh()->profile_photo_path;
        $this->assertIsString($firstPath);
        Storage::disk('local')->assertExists($firstPath);
        Storage::disk('public')->assertDirectoryEmpty('student-profiles/'.$student->id);
        $this->assertArrayNotHasKey('profile_photo_path', $upload->json('data'));

        $this->actingAs($student, 'sanctum')
            ->get('/api/user/profile/photo')
            ->assertOk()
            ->assertHeader('X-Content-Type-Options', 'nosniff')
            ->assertStreamedContent($firstContents);

        $secondFile = $this->fakeImage('second.png');
        $this->uploadPhoto($student, $secondFile)->assertOk();
        $secondPath = $student->studentProfile->fresh()->profile_photo_path;
        $this->assertNotSame($firstPath, $secondPath);
        Storage::disk('local')->assertMissing($firstPath);
        Storage::disk('local')->assertExists($secondPath);

        $this->actingAs($student, 'sanctum')
            ->deleteJson('/api/user/profile/photo')
            ->assertOk()
            ->assertJsonPath('data.profile_photo_url', null);

        $this->assertNull($student->studentProfile->fresh()->profile_photo_path);
        Storage::disk('local')->assertMissing($secondPath);
    }

    public function test_replacement_warns_and_preserves_old_file_when_cleanup_returns_false(): void
    {
        $student = $this->createStudent();
        $oldPath = 'student-profiles/'.$student->id.'/old.png';
        $localDisk = Storage::disk('local');
        $student->studentProfile->update(['profile_photo_path' => $oldPath]);
        $localDisk->put($oldPath, 'old photo');
        $this->mockPhotoDeleteFailure($oldPath, false);
        $this->expectCleanupFailureLog($student, $oldPath);

        $newFile = $this->fakeImage('replacement.png');
        $newContents = file_get_contents($newFile->getRealPath());
        $response = $this->uploadPhoto($student, $newFile)
            ->assertOk()
            ->assertJsonPath('warning', 'File foto profil lama memerlukan pembersihan.')
            ->assertJsonPath('data.profile_photo_url', route('api.user.profile-photo'));
        $newPath = $student->studentProfile->fresh()->profile_photo_path;

        $this->assertNotSame($oldPath, $newPath);
        $this->assertDatabaseHas('student_profiles', [
            'user_id' => $student->id,
            'profile_photo_path' => $newPath,
        ], 'mysql');
        $localDisk->assertExists($oldPath);
        $this->assertSame('old photo', $localDisk->get($oldPath));
        $localDisk->assertExists($newPath);
        $this->assertResponseDoesNotExposePaths($response, $oldPath, $newPath);

        $this->actingAs($student, 'sanctum')
            ->get('/api/user/profile/photo')
            ->assertOk()
            ->assertStreamedContent($newContents);
    }

    public function test_replacement_warns_and_preserves_old_file_when_cleanup_throws(): void
    {
        $student = $this->createStudent();
        $oldPath = 'student-profiles/'.$student->id.'/old.png';
        $localDisk = Storage::disk('local');
        $student->studentProfile->update(['profile_photo_path' => $oldPath]);
        $localDisk->put($oldPath, 'old photo');
        $this->mockPhotoDeleteFailure($oldPath, true);
        $this->expectCleanupFailureLog($student, $oldPath, true);

        $newFile = $this->fakeImage('replacement.png');
        $newContents = file_get_contents($newFile->getRealPath());
        $response = $this->uploadPhoto($student, $newFile)
            ->assertOk()
            ->assertJsonPath('warning', 'File foto profil lama memerlukan pembersihan.')
            ->assertJsonPath('data.profile_photo_url', route('api.user.profile-photo'));
        $newPath = $student->studentProfile->fresh()->profile_photo_path;

        $this->assertNotSame($oldPath, $newPath);
        $this->assertDatabaseHas('student_profiles', [
            'user_id' => $student->id,
            'profile_photo_path' => $newPath,
        ], 'mysql');
        $localDisk->assertExists($oldPath);
        $this->assertSame('old photo', $localDisk->get($oldPath));
        $localDisk->assertExists($newPath);
        $this->assertResponseDoesNotExposePaths($response, $oldPath, $newPath);

        $this->actingAs($student, 'sanctum')
            ->get('/api/user/profile/photo')
            ->assertOk()
            ->assertStreamedContent($newContents);
    }

    public function test_deletion_warns_and_keeps_old_file_when_cleanup_returns_false(): void
    {
        $student = $this->createStudent();
        $oldPath = 'student-profiles/'.$student->id.'/old.png';
        $localDisk = Storage::disk('local');
        $localDisk->put($oldPath, 'old photo');
        $student->studentProfile->update(['profile_photo_path' => $oldPath]);
        $this->mockPhotoDeleteFailure($oldPath, false);
        $this->expectCleanupFailureLog($student, $oldPath);

        $response = $this->actingAs($student, 'sanctum')
            ->deleteJson('/api/user/profile/photo')
            ->assertOk()
            ->assertJsonPath('warning', 'File foto profil memerlukan pembersihan.')
            ->assertJsonPath('data.profile_photo_url', null);

        $this->assertDatabaseHas('student_profiles', [
            'user_id' => $student->id,
            'profile_photo_path' => null,
        ], 'mysql');
        $this->assertNull($student->studentProfile->fresh()->profile_photo_path);
        $localDisk->assertExists($oldPath);
        $this->assertSame('old photo', $localDisk->get($oldPath));
        $this->assertResponseDoesNotExposePaths($response, $oldPath);
    }

    public function test_deletion_warns_and_keeps_old_file_when_cleanup_throws(): void
    {
        $student = $this->createStudent();
        $oldPath = 'student-profiles/'.$student->id.'/old.png';
        $localDisk = Storage::disk('local');
        $localDisk->put($oldPath, 'old photo');
        $student->studentProfile->update(['profile_photo_path' => $oldPath]);
        $this->mockPhotoDeleteFailure($oldPath, true);
        $this->expectCleanupFailureLog($student, $oldPath, true);

        $response = $this->actingAs($student, 'sanctum')
            ->deleteJson('/api/user/profile/photo')
            ->assertOk()
            ->assertJsonPath('warning', 'File foto profil memerlukan pembersihan.')
            ->assertJsonPath('data.profile_photo_url', null);

        $this->assertDatabaseHas('student_profiles', [
            'user_id' => $student->id,
            'profile_photo_path' => null,
        ], 'mysql');
        $this->assertNull($student->studentProfile->fresh()->profile_photo_path);
        $localDisk->assertExists($oldPath);
        $this->assertSame('old photo', $localDisk->get($oldPath));
        $this->assertResponseDoesNotExposePaths($response, $oldPath);
    }

    public function test_profile_api_does_not_expose_the_internal_storage_path(): void
    {
        $student = $this->createStudent();
        $this->uploadPhoto($student, $this->fakeImage('private.png'))->assertOk();
        $profileResponse = $this->actingAs($student, 'sanctum')->getJson('/api/user');

        $profileResponse->assertOk()
            ->assertJsonPath('student_profile.profile_photo_url', route('api.user.profile-photo'));
        $this->assertArrayNotHasKey('profile_photo_path', $profileResponse->json('student_profile'));
    }

    public function test_guest_cannot_manage_or_read_a_profile_photo(): void
    {
        $this->post('/api/user/profile/photo', [
            'photo' => $this->fakeImage('guest.png'),
        ], ['Accept' => 'application/json'])->assertUnauthorized();

        $this->getJson('/api/user/profile/photo')->assertUnauthorized();
        $this->deleteJson('/api/user/profile/photo')->assertUnauthorized();
    }

    public function test_admin_cannot_manage_or_read_a_profile_photo(): void
    {
        $admin = $this->createUser('active', 'admin');

        $this->actingAs($admin, 'sanctum')
            ->post('/api/user/profile/photo', [
                'photo' => $this->fakeImage('admin.png'),
            ], ['Accept' => 'application/json'])
            ->assertForbidden();

        $this->actingAs($admin, 'sanctum')
            ->getJson('/api/user/profile/photo')
            ->assertForbidden();

        $this->actingAs($admin, 'sanctum')
            ->deleteJson('/api/user/profile/photo')
            ->assertForbidden();
    }

    public function test_inactive_student_cannot_manage_or_read_a_profile_photo(): void
    {
        foreach (['suspended', 'deactivated'] as $status) {
            $student = $this->createStudent($status);

            $this->actingAs($student, 'sanctum')
                ->post('/api/user/profile/photo', [
                    'photo' => $this->fakeImage($status.'.png'),
                ], ['Accept' => 'application/json'])
                ->assertForbidden();

            $this->actingAs($student, 'sanctum')
                ->getJson('/api/user/profile/photo')
                ->assertForbidden();

            $this->actingAs($student, 'sanctum')
                ->deleteJson('/api/user/profile/photo')
                ->assertForbidden();
        }
    }

    public function test_student_cannot_read_another_students_photo_or_supply_an_owner_id(): void
    {
        $owner = $this->createStudent();
        $attacker = $this->createStudent();
        $path = 'student-profiles/'.$owner->id.'/private.png';
        $owner->studentProfile->update(['profile_photo_path' => $path]);
        Storage::disk('local')->put($path, 'private image');

        $this->actingAs($attacker, 'sanctum')
            ->getJson('/api/user/profile/photo')
            ->assertNotFound();

        $this->actingAs($attacker, 'sanctum')
            ->getJson('/api/user/profile/photo?user_id='.$owner->id)
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['user_id']);
    }

    public function test_only_jpeg_and_png_up_to_five_megabytes_are_accepted(): void
    {
        $student = $this->createStudent();

        $this->uploadPhoto($student, $this->fakeImage('accepted.jpg'))->assertOk();
        $this->uploadPhoto($student, $this->fakeImage('accepted.png')->size(5120))
            ->assertOk();
        $this->uploadPhoto($student, $this->fakeImage('accepted.jpeg'))->assertOk();
        $currentPath = $student->studentProfile->fresh()->profile_photo_path;

        $this->uploadPhoto($student, $this->fakeImage('disallowed.webp'))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['photo']);
        $this->uploadPhoto($student, $this->fakeImage('too-large.png')->size(5121))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['photo']);

        $this->assertSame($currentPath, $student->studentProfile->fresh()->profile_photo_path);
        Storage::disk('local')->assertExists($currentPath);
    }

    public function test_rejected_client_paths_do_not_change_the_profile(): void
    {
        $student = $this->createStudent();

        $this->actingAs($student, 'sanctum')
            ->post('/api/user/profile/photo', [
                'photo' => $this->fakeImage('rejected.png'),
                'user_id' => $student->id,
                'profile_photo_path' => 'outside/path.png',
            ], ['Accept' => 'application/json'])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['user_id', 'profile_photo_path']);

        $this->assertNull($student->studentProfile->fresh()->profile_photo_path);
        Storage::disk('local')->assertDirectoryEmpty('student-profiles/'.$student->id);
    }

    public function test_failed_database_update_removes_new_file_and_preserves_old_photo(): void
    {
        $student = $this->createStudent();
        $oldPath = 'student-profiles/'.$student->id.'/existing.png';
        $student->studentProfile->update(['profile_photo_path' => $oldPath]);
        Storage::disk('local')->put($oldPath, 'old photo');

        StudentProfile::updating(function (): void {
            throw new RuntimeException('Simulated profile update failure.');
        });

        $this->withoutExceptionHandling();

        try {
            $this->uploadPhoto($student, $this->fakeImage('replacement.png'));
            $this->fail('The simulated profile update failure should be rethrown.');
        } catch (RuntimeException $exception) {
            $this->assertSame('Simulated profile update failure.', $exception->getMessage());
        }

        $this->assertSame($oldPath, $student->studentProfile->fresh()->profile_photo_path);
        Storage::disk('local')->assertExists($oldPath);
        $this->assertSame(
            [$oldPath],
            Storage::disk('local')->allFiles('student-profiles/'.$student->id),
        );
    }

    private function createStudent(string $status = 'active'): User
    {
        $user = $this->createUser($status);
        $user->studentProfile()->create([
            'nim' => 'NIM'.strtoupper(substr(str_replace('-', '', (string) Str::uuid()), 0, 20)),
            'university_name' => 'Universitas Foto Profil',
            'study_program' => 'Teknik Informatika',
            'whatsapp_number' => '081234567890',
        ]);

        return $user;
    }

    private function createUser(string $status, string $role = 'student'): User
    {
        $user = User::factory()->create();
        $user->role = $role;
        $user->account_status = $status;
        $user->save();

        return $user;
    }

    private function fakeImage(string $name): UploadedFile
    {
        return UploadedFile::fake()->image($name);
    }

    private function uploadPhoto(User $user, UploadedFile $photo)
    {
        return $this->actingAs($user, 'sanctum')
            ->post('/api/user/profile/photo', [
                'photo' => $photo,
            ], ['Accept' => 'application/json']);
    }

    private function mockPhotoDeleteFailure(string $oldPath, bool $throws)
    {
        $localDisk = Storage::disk('local');
        $mockDisk = Mockery::mock($localDisk)->makePartial();
        $mockDisk->shouldReceive('exists')
            ->once()
            ->with($oldPath)
            ->andReturn(true);
        $delete = $mockDisk->shouldReceive('delete')
            ->once()
            ->with($oldPath);

        if ($throws) {
            $delete->andThrow(new RuntimeException('Simulated old photo cleanup failure.'));
        } else {
            $delete->andReturn(false);
        }

        Storage::shouldReceive('disk')
            ->with('local')
            ->zeroOrMoreTimes()
            ->andReturn($mockDisk);

        return $localDisk;
    }

    private function expectCleanupFailureLog(User $student, string $oldPath, bool $throws = false): void
    {
        Log::shouldReceive('error')
            ->once()
            ->withArgs(function (string $message, array $context) use ($student, $oldPath, $throws): bool {
                if ($throws) {
                    return $message === 'Failed to remove profile photo file.'
                        && $context['user_id'] === (string) $student->id
                        && $context['path'] === $oldPath
                        && $context['cleanup_exception_class'] === RuntimeException::class;
                }

                return $message === 'Failed to remove profile photo file.'
                    && $context['user_id'] === (string) $student->id
                    && $context['path'] === $oldPath
                    && ! array_key_exists('cleanup_exception_class', $context);
            });
    }

    private function assertResponseDoesNotExposePaths(
        \Illuminate\Testing\TestResponse $response,
        string $oldPath,
        ?string $newPath = null,
    ): void {
        $this->assertStringNotContainsString($oldPath, $response->getContent());
        if ($newPath !== null) {
            $this->assertStringNotContainsString($newPath, $response->getContent());
        }
        $this->assertArrayNotHasKey('profile_photo_path', $response->json('data'));
    }
}
