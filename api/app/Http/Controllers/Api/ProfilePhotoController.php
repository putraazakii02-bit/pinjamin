<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Profile\StoreProfilePhotoRequest;
use App\Models\StudentProfile;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use RuntimeException;
use Symfony\Component\HttpFoundation\StreamedResponse;
use Throwable;

class ProfilePhotoController extends Controller
{
    public function store(StoreProfilePhotoRequest $request): JsonResponse
    {
        $user = $request->user();
        $userId = (string) $user->getAuthIdentifier();
        $directory = 'student-profiles/'.$userId;
        $file = $request->file('photo');
        $newPath = $file->storeAs(
            $directory,
            Str::uuid().'.'.$file->extension(),
            'local'
        );

        if ($newPath === false) {
            throw new RuntimeException('Unable to store profile photo.');
        }

        try {
            $oldPath = DB::transaction(function () use ($userId, $newPath): ?string {
                $profile = StudentProfile::query()
                    ->lockForUpdate()
                    ->findOrFail($userId);
                $oldPath = $profile->profile_photo_path;
                $profile->profile_photo_path = $newPath;
                $profile->save();

                return $oldPath;
            });
        } catch (Throwable $exception) {
            $this->removePhotoFile($newPath, $userId);
            throw $exception;
        }

        $response = [
            'message' => 'Foto profil berhasil diperbarui.',
            'data' => [
                'profile_photo_url' => route('api.user.profile-photo'),
            ],
        ];

        if ($oldPath !== null && ! $this->removePhotoFile($oldPath, $userId)) {
            $response['warning'] = 'File foto profil lama memerlukan pembersihan.';
        }

        return response()->json($response);
    }

    public function show(Request $request): StreamedResponse
    {
        $this->rejectClientPath($request);
        $user = $request->user();
        $this->ensureStudent($user->role);

        $profile = StudentProfile::query()->findOrFail($user->getAuthIdentifier());
        $path = $profile->profile_photo_path;
        abort_unless(is_string($path) && $this->isOwnedPhotoPath(
            $path,
            (string) $user->getAuthIdentifier()
        ), 404);

        $disk = Storage::disk('local');
        abort_unless($disk->exists($path), 404);

        return $disk->response($path, headers: [
            'Content-Type' => $disk->mimeType($path),
            'X-Content-Type-Options' => 'nosniff',
            'Cache-Control' => 'private, no-store, max-age=0',
            'Pragma' => 'no-cache',
        ]);
    }

    public function destroy(Request $request): JsonResponse
    {
        $this->rejectClientPath($request);
        $user = $request->user();
        $this->ensureStudent($user->role);
        $userId = (string) $user->getAuthIdentifier();

        $oldPath = DB::transaction(function () use ($userId): ?string {
            $profile = StudentProfile::query()
                ->lockForUpdate()
                ->findOrFail($userId);
            $oldPath = $profile->profile_photo_path;
            $profile->profile_photo_path = null;
            $profile->save();

            return $oldPath;
        });

        $response = [
            'message' => 'Foto profil berhasil dihapus.',
            'data' => ['profile_photo_url' => null],
        ];

        if ($oldPath !== null && ! $this->removePhotoFile($oldPath, $userId)) {
            $response['warning'] = 'File foto profil memerlukan pembersihan.';
        }

        return response()->json($response);
    }

    private function ensureStudent(string $role): void
    {
        abort_unless($role === 'student', 403);
    }

    private function rejectClientPath(Request $request): void
    {
        $request->validate([
            'user_id' => ['prohibited'],
            'profile_photo_path' => ['prohibited'],
            'path' => ['prohibited'],
        ]);
    }

    private function isOwnedPhotoPath(string $path, string $userId): bool
    {
        $prefix = 'student-profiles/'.$userId.'/';
        $filename = str_starts_with($path, $prefix)
            ? substr($path, strlen($prefix))
            : '';

        return $filename !== '' && ! str_contains($filename, '/');
    }

    private function removePhotoFile(string $path, string $userId): bool
    {
        if (! $this->isOwnedPhotoPath($path, $userId)) {
            $this->logCleanupFailure('Profile photo path is outside the owner directory.', [
                'user_id' => $userId,
                'path' => $path,
            ]);

            return false;
        }

        try {
            $disk = Storage::disk('local');
            if (! $disk->exists($path) || $disk->delete($path)) {
                return true;
            }
        } catch (Throwable $exception) {
            $this->logCleanupFailure('Failed to remove profile photo file.', [
                'user_id' => $userId,
                'path' => $path,
                'cleanup_exception_class' => $exception::class,
            ]);

            return false;
        }

        $this->logCleanupFailure('Failed to remove profile photo file.', [
            'user_id' => $userId,
            'path' => $path,
        ]);

        return false;
    }

    /**
     * @param  array<string, int|string|null>  $context
     */
    private function logCleanupFailure(string $message, array $context): void
    {
        try {
            Log::error($message, $context);
        } catch (Throwable) {
        }
    }
}
