/// Data model for a movie as returned by the backend.
class Movie {
  final int id;
  final String title;
  final String? originalTitle;
  final String? releaseDate;
  final String? year;
  final String? language;
  final String? overview;
  final String? genre;
  final String? posterUrl;
  final String? backdropUrl;
  final String? cast;
  final double? rating;
  final int? tmdbId;

  const Movie({
    required this.id,
    required this.title,
    this.originalTitle,
    this.releaseDate,
    this.year,
    this.language,
    this.overview,
    this.genre,
    this.posterUrl,
    this.backdropUrl,
    this.cast,
    this.rating,
    this.tmdbId,
  });

  factory Movie.fromJson(Map<String, dynamic> json) => Movie(
        id: json['id'] as int,
        title: json['title'] as String,
        originalTitle: json['original_title'] as String?,
        releaseDate: json['release_date'] as String?,
        year: json['year'] as String?,
        language: json['language'] as String?,
        overview: json['overview'] as String?,
        genre: json['genre'] as String?,
        posterUrl: json['poster_url'] as String?,
        backdropUrl: json['backdrop_url'] as String?,
        cast: json['cast'] as String?,
        rating: (json['rating'] as num?)?.toDouble(),
        tmdbId: json['tmdb_id'] as int?,
      );

  String get yearWithTitle => year == null ? title : '$title ($year)';
}