
<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <meta name="description"
          content="Salima — Teman Baik dalam Kehidupan Muslim.">

    <meta name="theme-color" content="#174E40">

    <title>@yield('title', 'Salima — Teman Baik dalam Kehidupan Muslim')</title>

    @vite(['resources/css/app.css', 'resources/js/app.js'])
</head>

<body class="min-h-screen bg-[#F7F5EE] text-[#24352E] antialiased">

    @yield('content')

</body>
</html>
