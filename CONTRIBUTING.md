# Intern Contribution Guide

Welcome to the **Prozy** development team! To ensure a smooth development process and clean code management, we use the **Git Branching & Pull Request** workflow.

Please follow these steps for every task you are assigned:

---

## Step 1: Clone the Repository
If you haven't already, clone the repository to your local machine:
```bash
git clone https://github.com/syedsaad-8008/Prozy.git
cd Prozy
```

---

## Step 2: Create a Feature Branch
Before you start coding, always pull the latest changes from `main` and create a new branch. **Never commit directly to the `main` branch.**

Name your branch using the format `intern/<your-name>/<feature-name>`:
```bash
# 1. Switch to main branch
git checkout main

# 2. Get latest changes
git pull origin main

# 3. Create and switch to your feature branch
git checkout -b intern/yourname/feature-name
```
*Example: `git checkout -b intern/john/login-validation`*

---

## Step 3: Write Code and Commit
Write your code, test it locally, and ensure the app builds successfully. 

When you're ready to save your changes in Git:
```bash
# 1. Stage your changes
git add .

# 2. Commit with a clear, descriptive message
git commit -m "Add phone number validation to login screen"
```

---

## Step 4: Push Your Branch to GitHub
Upload your local branch to the GitHub repository:
```bash
git push -u origin intern/yourname/feature-name
```

---

## Step 5: Open a Pull Request (PR)
Once your branch is pushed:
1. Go to the repository on GitHub: [syedsaad-8008/Prozy](https://github.com/syedsaad-8008/Prozy).
2. You will see a yellow banner: *"intern/yourname/feature-name had recent pushes..."*. Click **Compare & pull request**.
3. Write a brief description of what you did:
   - What feature did you add or bug did you fix?
   - Any screenshots of UI changes (if applicable).
4. Click **Create pull request**.
5. Notify the project manager (owner) to review and merge your changes.

**Important Note:** Do not merge your own Pull Request. It must be reviewed and merged by the project manager.
