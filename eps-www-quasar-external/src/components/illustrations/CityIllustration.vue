<template>
    <!-- the banner art: a city hall and its skyline, with residents speaking up -->
    <svg viewBox="0 0 520 380" xmlns="http://www.w3.org/2000/svg" aria-hidden="true">
        <circle cx="420" cy="78" r="46" fill="#FFC900" opacity=".9" />

        <!-- skyline -->
        <g fill="#fff" opacity=".14">
            <rect x="30" y="200" width="66" height="160" rx="6" />
            <rect x="104" y="160" width="52" height="200" rx="6" />
            <rect x="372" y="178" width="58" height="182" rx="6" />
            <rect x="438" y="226" width="56" height="134" rx="6" />
        </g>
        <g fill="#fff" opacity=".3">
            <path v-for="w in windows" :key="w" :d="`M${w}h10v12h-10z`" />
        </g>

        <!-- city hall -->
        <path d="M260 132 L378 204 H142 Z" fill="#fff" />
        <rect x="150" y="204" width="220" height="18" fill="#DCE7FB" />
        <rect x="160" y="222" width="200" height="120" fill="#fff" />
        <g fill="#2F62B5">
            <rect v-for="x in [176, 212, 290, 326]" :key="x" :x="x" y="236" width="18" height="92" rx="9" />
            <path d="M240 342 V276 a20 20 0 0 1 40 0 V342 Z" />
            <circle cx="260" cy="178" r="13" />
        </g>
        <rect x="142" y="342" width="236" height="10" fill="#DCE7FB" />
        <rect x="120" y="352" width="280" height="10" rx="3" fill="#C4D6F5" />
        <path d="M260 132 V92" stroke="#fff" stroke-width="4" stroke-linecap="round" />
        <path d="M262 94 h34 l-8 10 l8 10 h-34 z" fill="#FFC900" />

        <!-- voices -->
        <g>
            <rect x="34" y="62" width="142" height="80" rx="22" fill="#fff" />
            <path d="M74 140 v26 l30 -26 z" fill="#fff" />
            <circle v-for="x in [70, 105, 140]" :key="x" :cx="x" cy="102" r="10" fill="#FFC900" />
        </g>
        <g>
            <rect x="356" y="132" width="116" height="66" rx="20" fill="#FFC900" />
            <path d="M436 196 v22 l-24 -22 z" fill="#FFC900" />
            <path d="M394 165 l14 14 l27 -28" fill="none" stroke="#14305F" stroke-width="8" stroke-linecap="round" stroke-linejoin="round" />
        </g>
    </svg>
</template>

<script setup>
const windows = ['46 220', '70 220', '46 248', '70 248', '46 276', '70 276', '118 182', '136 182', '118 212', '136 212', '118 242', '386 200', '406 200', '386 230', '406 230', '452 248', '470 248', '452 278', '470 278'];
</script>
