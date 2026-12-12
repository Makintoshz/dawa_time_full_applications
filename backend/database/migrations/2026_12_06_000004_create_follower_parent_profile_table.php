<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('follower_parent_profile', function (Blueprint $table) {
            $table->foreignUlid('follower_id')->constrained()->cascadeOnDelete();
            $table->foreignUlid('parent_profile_id')->constrained()->cascadeOnDelete();
            $table->timestamps();

            $table->primary(['follower_id', 'parent_profile_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('follower_parent_profile');
    }
};
