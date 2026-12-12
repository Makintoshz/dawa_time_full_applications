<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUlids;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Laravel\Sanctum\HasApiTokens;

class Device extends Authenticatable
{
    use HasApiTokens, HasUlids;

    public const ROLE_PARENT = 'parent';

    public const ROLE_FOLLOWER = 'follower';

    protected $fillable = ['role', 'platform', 'locale', 'timezone', 'push_token', 'parent_profile_id', 'follower_id'];

    protected $hidden = ['push_token'];

    protected function casts(): array
    {
        return [
            'last_seen_at' => 'datetime',
            'synced_at' => 'datetime',
            'synced_version' => 'integer',
        ];
    }

    public function parentProfile(): BelongsTo
    {
        return $this->belongsTo(ParentProfile::class);
    }

    public function follower(): BelongsTo
    {
        return $this->belongsTo(Follower::class);
    }

    public function isParent(): bool
    {
        return $this->role === self::ROLE_PARENT;
    }

    public function isFollower(): bool
    {
        return $this->role === self::ROLE_FOLLOWER;
    }
}
