<?php

namespace App\Console\Commands;

use App\Models\RentalTransaction;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

class MarkOverdueRentalTransactions extends Command
{
    protected $signature = 'rental-transactions:mark-overdue';

    protected $description = 'Mark active rental transactions overdue after their due time.';

    public function handle(): int
    {
        $checkedAt = now();

        $transactionIds = RentalTransaction::query()
            ->where('status', 'active')
            ->where('due_at', '<=', $checkedAt)
            ->pluck('id');

        $count = 0;

        foreach ($transactionIds as $transactionId) {
            $markedOverdue = DB::transaction(function () use ($transactionId, $checkedAt): bool {
                $transaction = RentalTransaction::query()
                    ->whereKey($transactionId)
                    ->lockForUpdate()
                    ->first();

                if (
                    $transaction === null
                    || $transaction->status !== 'active'
                    || $transaction->due_at->greaterThan($checkedAt)
                ) {
                    return false;
                }

                $item = $transaction->item()->withTrashed()->firstOrFail();
                $transaction->status = 'overdue';
                $transaction->overdue_at = $checkedAt;
                $transaction->updated_at = $checkedAt;
                $transaction->save();

                $recipients = [
                    $transaction->borrower()->firstOrFail(),
                    $transaction->owner()->firstOrFail(),
                ];

                foreach ($recipients as $recipient) {
                    $recipient->inAppNotifications()->create([
                        'type' => 'rental_transaction',
                        'title' => 'Masa sewa berakhir',
                        'body' => (string) $recipient->getKey() === (string) $transaction->borrower_id
                        ? 'Masa sewa barang '.$item->title.' telah berakhir. Segera koordinasikan pengembalian dengan pemilik.'
                        : 'Masa sewa barang '.$item->title.' telah berakhir. Silakan koordinasikan pengembalian dengan peminjam.',
                        'data' => [
                            'action' => 'overdue',
                            'transaction_id' => $transaction->getKey(),
                            'actor' => [
                                'id' => null,
                                'name' => 'Sistem',
                            ],
                            'item' => [
                                'id' => $item->getKey(),
                                'title' => $item->title,
                            ],
                        ],
                    ]);
                }

                return true;
            });

            if ($markedOverdue) {
                $count++;
            }
        }

        $this->info("Marked {$count} rental transaction(s) as overdue.");

        return self::SUCCESS;
    }
}
