<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\MassPrunable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class PairingCode extends Model
{
    use HasUlids, MassPrunable;

    public const TTL_MINUTES = 5;

    public const SHORT_CODE_DIGITS = 8;

    protected $fillable = ['device_id', 'code_hash', 'short_code_hash', 'expires_at', 'consumed_at', 'parent_profile_id'];

    protected $hidden = ['code_hash', 'short_code_hash'];

    protected function casts(): array
    {
        return [
            'expires_at' => 'datetime',
            'consumed_at' => 'datetime',
        ];
    }

    public static function hashCode(string $code): string
    {
        return hash('sha256', $code);
    }

    public function device(): BelongsTo
    {
        return $this->belongsTo(Device::class);
    }

    public function parentProfile(): BelongsTo
    {
        return $this->belongsTo(ParentProfile::class);
    }

    public function scopeMatchingCode(Builder $query, string $code): Builder
    {
        if (preg_match('/^\d{'.self::SHORT_CODE_DIGITS.'}$/', $code) === 1) {
            return $query->where('short_code_hash', self::hashCode($code))->usable();
        }

        return $query->where('code_hash', self::hashCode($code));
    }

    public function scopeUsable(Builder $query): Builder
    {
        return $query->whereNull('consumed_at')->where('expires_at', '>', now());
    }

    public function isUsable(): bool
    {
        return $this->consumed_at === null && $this->expires_at->isFuture();
    }

    public function prunable(): Builder
    {
        return static::query()->where('expires_at', '<', now()->subHour());
    }
}
