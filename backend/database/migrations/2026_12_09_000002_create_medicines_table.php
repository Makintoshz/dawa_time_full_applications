<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('medicines', function (Blueprint $table) {
            $table->ulid('id')->primary();
            $table->foreignUlid('parent_profile_id')->constrained()->cascadeOnDelete();
            $table->string('name', 100);
            $table->string('dose', 100);
            $table->string('food_relation', 8)->default('any');
            $table->date('start_date');
            $table->date('end_date')->nullable();
            $table->timestamps();

            $table->index(['parent_profile_id', 'created_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('medicines');
    }
};
