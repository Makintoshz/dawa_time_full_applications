<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DoseEvent extends Model
{
    use HasUlids;

    public const STATUS_PENDING = 'pending';

    public const STATUS_TAKEN = 'taken';

    public const STATUS_MISSED = 'missed';

    public const STATUS_TAKEN_LATE = 'taken_late';

    public const STATUSES = [self::STATUS_PENDING, self::STATUS_TAKEN, self::STATUS_MISSED, self::STATUS_TAKEN_LATE];

    protected $fillable = ['parent_profile_id', 'medicine_id', 'scheduled_at', 'status', 'taken_at'];

    protected function casts(): array
    {
        return [
            'scheduled_at' => 'datetime',
            'taken_at' => 'datetime',
            'missed_notified_at' => 'datetime',
        ];
    }

    public function medicine(): BelongsTo
    {
        return $this->belongsTo(Medicine::class)->withTrashed();
    }

    public function parentProfile(): BelongsTo
    {
        return $this->belongsTo(ParentProfile::class);
    }
}
