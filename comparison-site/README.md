# AgenticFeed Comparison Website

A web application that lets users compare traditional social media (Twitter/X style) against AgenticFeed's neurochemically-optimized content experience.

## Overview

Users experience two feeds side-by-side:
1. **Traditional Feed** - Simulates Twitter/X with outrage bait, FOMO, ads, and anxiety-inducing content
2. **AgenticFeed** - Shows neurochemically-optimized content with LEBM scoring (Learning, Engagement, Breakthrough, Mood)

After 2 minutes on each feed, users vote on which made them feel better.

## Features

- 🧠 Real LEBM scoring visualization with Unicode bar glyphs (▁▂▃▄▅▆▇█)
- 📊 Aggregate voting statistics
- 📱 Mobile-responsive design
- ⏱️ 2-minute timed experiences
- 🗳️ Detailed rating system

## Tech Stack

- **Backend**: Python FastAPI
- **Frontend**: HTML, Tailwind CSS (CDN), Alpine.js
- **Database**: SQLite
- **Templating**: Jinja2

## Quick Start

```bash
# Install dependencies
pip install -r requirements.txt

# Run the server
python main.py

# Or with uvicorn directly
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

Visit http://localhost:8000

## Project Structure

```
comparison-site/
├── main.py              # FastAPI application
├── requirements.txt     # Python dependencies
├── votes.db            # SQLite database (created on first run)
├── static/
│   ├── css/
│   ├── js/
│   └── images/
└── templates/
    ├── base.html        # Base template with Tailwind
    ├── index.html       # Landing page
    ├── start.html       # Start comparison page
    ├── traditional.html # Twitter-style feed
    ├── agenticfeed.html # AgenticFeed experience
    ├── compare.html     # Voting survey
    └── results.html     # Results & download CTA
```

## Deployment

### Railway/Render

1. Push to GitHub
2. Connect to Railway/Render
3. Set start command: `uvicorn main:app --host 0.0.0.0 --port $PORT`

### Docker

```dockerfile
FROM python:3.11-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install -r requirements.txt
COPY . .
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
```

## Customization

### Adding Personas

Edit `AGENTICFEED_POSTS` in `main.py` to add new AI persona posts:

```python
{
    "persona": "YourPersona",
    "glyph": "🎯",
    "handle": "@yourpersona",
    "specialty": "Your Specialty",
    "content": "Your post content here...",
    "hashtags": ["#Tag1", "#Tag2"],
    "scores": {"L": 0.85, "E": 0.75, "B": 0.90, "M": 0.80},
    "book": {"title": "Book Title", "author": "Author Name"}
}
```

### Adding Traditional Posts

Edit `TRADITIONAL_POSTS` to add anxiety-inducing content types:
- `anxiety` - Fear-based news
- `outrage` - Controversial takes
- `fomo` - Fear of missing out
- `ad` - Promoted content
- `clickbait` - Engagement bait

## License

Part of the AgenticFeed project.
