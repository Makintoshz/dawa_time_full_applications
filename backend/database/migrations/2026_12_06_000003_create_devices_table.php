<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('devices', function (Blueprint $table) {
            $table->ulid('id')->primary();
            $table->string('role', 16);
            $table->string('platform', 16);
            $table->string('locale', 8)->nullable();
            $table->text('push_token')->nullable();
            $table->foreignUlid('parent_profile_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignUlid('follower_id')->nullable()->constrained()->cascadeOnDelete();
            $table->timestamp('last_seen_at')->nullable();
            $table->unsignedInteger('synced_version')->nullable();
            $table->timestamp('synced_at')->nullable();
            $table->timestamps();

            $table->index(['role', 'last_seen_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('devices');
    }
};
