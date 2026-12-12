<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Medicine extends Model
{
    use HasUlids, SoftDeletes;

    public const FOOD_BEFORE = 'before';

    public const FOOD_AFTER = 'after';

    public const FOOD_ANY = 'any';

    public const FOOD_RELATIONS = [self::FOOD_BEFORE, self::FOOD_AFTER, self::FOOD_ANY];

    protected $fillable = ['name', 'dose', 'food_relation', 'start_date', 'end_date'];

    protected function casts(): array
    {
        return [
            'start_date' => 'date:Y-m-d',
            'end_date' => 'date:Y-m-d',
            'paused_at' => 'datetime',
        ];
    }

    public function parentProfile(): BelongsTo
    {
        return $this->belongsTo(ParentProfile::class);
    }

    public function doseTimes(): HasMany
    {
        return $this->hasMany(DoseTime::class)->orderBy('time');
    }

    public function doseTimeStrings(): array
    {
        return $this->doseTimes->pluck('time')->values()->all();
    }

    public function photoPath(): ?string
    {
        return $this->photo_id === null ? null : self::photoPathFor($this->parent_profile_id, $this->photo_id);
    }

    public static function photoPathFor(string $profileId, string $photoId): string
    {
        return "photos/{$profileId}/{$photoId}.jpg";
    }
}
