# AI Photo Enhancer (Flutter)

## GitHub Actions দিয়ে APK বানানোর নিয়ম:
1. এই ফাইলগুলো GitHub রিপোজিটরিতে পুশ করুন (`main` বা `master` ব্রাঞ্চে)।
2. GitHub রিপোজিটরির **Settings > Secrets and variables > Actions** থেকে **New repository secret** ক্লিক করে `REPLICATE_API_TOKEN` নামে আপনার Replicate API Token সেভ করুন।
3. **Actions** ট্যাবে গিয়ে **Build Flutter APK** ওয়ার্কফ্লো শেষ হলে **Artifacts** থেকে `app-release-apk` ডাউনলোড করুন।
