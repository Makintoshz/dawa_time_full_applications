<?php

namespace App\Actions\Medicines;

use App\Models\Medicine;

final class ReplaceDoseTimes
{
    public static function apply(Medicine $medicine, array $times): void
    {
        $medicine->doseTimes()->delete();
        foreach (array_values(array_unique($times)) as $time) {
            $medicine->doseTimes()->create(['time' => $time]);
        }
    }
}
